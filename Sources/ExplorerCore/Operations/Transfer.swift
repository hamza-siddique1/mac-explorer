import Foundation

public enum TransferMode: Sendable { case copy, move }

public enum ConflictChoice: Sendable { case replace, skip, keepBoth, cancel }

public struct ConflictAnswer: Sendable {
    public var choice: ConflictChoice
    public var applyToAll: Bool

    public init(_ choice: ConflictChoice, applyToAll: Bool = false) {
        self.choice = choice
        self.applyToAll = applyToAll
    }
}

public struct TransferProgress: Sendable {
    public let currentName: String
    public let completedBytes: Int64
    public let totalBytes: Int64
}

public struct OperationFailure: Sendable {
    public let url: URL
    public let message: String

    init(_ url: URL, _ error: Error) {
        self.url = url
        message = error.localizedDescription
    }
}

public struct OperationResult: Sendable {
    /// Items that now exist at a new location.
    public var created: [URL] = []
    /// Sources that were fully handled.
    public var completed: [URL] = []
    public var failures: [OperationFailure] = []
    public var cancelled = false
    /// How to reverse the operation, if it can be reversed.
    public var undo: UndoRecord?

    public init() {}
}

/// Copy, move, rename, create and delete. Blocking: call off the main thread.
public struct FileOperations {
    var trash: Trashing
    var isSameVolume: (URL, URL) -> Bool

    public init(trash: Trashing = SystemTrash()) {
        self.trash = trash
        isSameVolume = FileSystem.isSameVolume
    }

    /// Copies or moves items into a folder. Nothing is overwritten unless `resolve` says Replace.
    public func transfer(
        _ sources: [URL], to folder: URL, mode: TransferMode,
        resolve: (_ source: URL, _ existing: URL) -> ConflictAnswer,
        progress: @escaping (TransferProgress) -> Void = { _ in },
        isCancelled: @escaping () -> Bool = { false }
    ) -> OperationResult {
        var result = OperationResult()
        var undoSteps: [[UndoRecord.Step]] = []
        var remembered: ConflictChoice?

        let sizes = sources.map { source in
            mode == .move && isSameVolume(source, folder) ? 0 : FileSystem.byteSize(source, isCancelled: isCancelled)
        }
        let total = sizes.reduce(0, +)
        var done: Int64 = 0

        for (source, size) in zip(sources, sizes) {
            if isCancelled() { result.cancelled = true; break }
            defer { done += size }
            let name = source.lastPathComponent
            progress(TransferProgress(currentName: name, completedBytes: done, totalBytes: total))
            do {
                guard FileSystem.exists(source) else { throw FileOperationError.missing(name) }
                let isDirectory = FileSystem.isDirectory(source)
                if isDirectory && FileSystem.isFolder(folder, inside: source) {
                    throw FileOperationError.intoItself(name)
                }
                var target = folder.appendingPathComponent(name)
                var replace = false

                if FileSystem.exists(target) {
                    if FileSystem.isSameItem(source.deletingLastPathComponent(), folder) {
                        // Moving to where it already is does nothing; copying makes a second copy.
                        if mode == .move { result.completed.append(source); continue }
                        target = FileSystem.freeName(for: name, in: folder, isFolder: isDirectory)
                    } else {
                        var choice = remembered
                        if choice == nil {
                            let answer = resolve(source, target)
                            choice = answer.choice
                            if answer.applyToAll { remembered = answer.choice }
                        }
                        switch choice! {
                        case .replace: replace = true
                        case .keepBoth: target = FileSystem.freeName(for: name, in: folder, isFolder: isDirectory)
                        case .skip: continue
                        case .cancel: result.cancelled = true
                        }
                        if result.cancelled { break }
                    }
                }

                let report: (Int64) -> Void = { bytes in
                    progress(TransferProgress(currentName: name, completedBytes: done + bytes, totalBytes: total))
                }
                let outcome = try transferOne(source, to: target, mode: mode, replace: replace,
                                              isCancelled: isCancelled, onBytes: report)
                result.created.append(target)
                if let warning = outcome.warning {
                    result.failures.append(OperationFailure(source, warning))
                } else {
                    result.completed.append(source)
                    if mode == .move {
                        var steps = [UndoRecord.Step(current: target, original: source)]
                        if let old = outcome.replaced {
                            steps.append(UndoRecord.Step(current: old, original: target))
                        }
                        undoSteps.append(steps)
                    }
                }
            } catch FileOperationError.cancelled {
                result.cancelled = true
                break
            } catch {
                result.failures.append(OperationFailure(source, error))
            }
        }

        if !undoSteps.isEmpty {
            result.undo = UndoRecord(name: "Move", steps: undoSteps.reversed().flatMap { $0 })
        }
        return result
    }

    private struct Outcome {
        /// Where a replaced item went, if it can be brought back.
        var replaced: URL?
        /// The new copy is fine but the original could not be removed.
        var warning: Error?
    }

    /// First brings the new item into the target folder under a temporary name, and only when that
    /// has fully succeeded puts it in place. A failure or cancel leaves source and target untouched.
    private func transferOne(
        _ source: URL, to target: URL, mode: TransferMode, replace: Bool,
        isCancelled: @escaping () -> Bool, onBytes: @escaping (Int64) -> Void
    ) throws -> Outcome {
        let folder = target.deletingLastPathComponent()
        let staging = folder.appendingPathComponent(".th-partial-\(UUID().uuidString)")
        var renamed = false

        if mode == .move && isSameVolume(source, folder) {
            do {
                try FileSystem.renameExclusively(source, to: staging)
                renamed = true
            } catch let error as POSIXError where error.code == .EXDEV {
                // Another volume after all: copy instead.
            }
        }
        if !renamed {
            do {
                try FileCopier.copy(source, to: staging, isCancelled: isCancelled, onBytes: onBytes)
                if mode == .move { try FileCopier.verify(source, matches: staging) }
            } catch {
                try? FileManager.default.removeItem(at: staging)
                throw error
            }
        }

        var outcome = Outcome()
        do {
            if replace {
                outcome.replaced = try swapIn(staging, replacing: target)
            } else {
                try FileSystem.renameExclusively(staging, to: target)
            }
        } catch {
            if renamed {
                try? FileSystem.renameExclusively(staging, to: source)
            } else {
                try? FileManager.default.removeItem(at: staging)
            }
            throw error
        }

        if mode == .move && !renamed {
            do {
                try FileManager.default.removeItem(at: source)
            } catch {
                outcome.warning = FileOperationError.message(
                    "“\(source.lastPathComponent)” was copied, but the original could not be removed: \(error.localizedDescription)")
            }
        }
        return outcome
    }

    /// Sends the old item to the Trash and moves the new one into its place.
    /// Returns the old item's location in the Trash.
    func swapIn(_ new: URL, replacing target: URL) throws -> URL? {
        if let trashed = try? trash.trash(target) {
            do {
                try FileSystem.renameExclusively(new, to: target)
            } catch {
                try? FileSystem.renameExclusively(trashed, to: target)
                throw error
            }
            return trashed
        }
        // This volume has no Trash: keep the old item aside until the new one is in place.
        let aside = target.deletingLastPathComponent().appendingPathComponent(".th-old-\(UUID().uuidString)")
        try FileSystem.renameExclusively(target, to: aside)
        do {
            try FileSystem.renameExclusively(new, to: target)
        } catch {
            try? FileSystem.renameExclusively(aside, to: target)
            throw error
        }
        try? FileManager.default.removeItem(at: aside)
        return nil
    }
}
