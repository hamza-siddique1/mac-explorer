import Foundation

public enum NewItemKind: CaseIterable, Sendable {
    case folder, blank, text, php, html

    public var defaultName: String {
        switch self {
        case .folder: return "New Folder"
        case .blank: return "New File"
        case .text: return "New File.txt"
        case .php: return "New File.php"
        case .html: return "New File.html"
        }
    }
}

extension FileOperations {
    /// Creates an empty file or folder, numbering the name if it is taken.
    public func create(_ kind: NewItemKind, in folder: URL) throws -> URL {
        let url = FileSystem.freeName(for: kind.defaultName, in: folder, isFolder: kind == .folder)
        if kind == .folder {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        } else {
            try Data().write(to: url, options: .withoutOverwriting)
        }
        return url
    }

    public func rename(
        _ source: URL, to newName: String,
        resolve: (_ source: URL, _ existing: URL) -> ConflictAnswer
    ) -> OperationResult {
        var result = OperationResult()
        do {
            guard !newName.isEmpty, newName != ".", newName != "..",
                  !newName.contains("/"), !newName.contains(":") else {
                throw FileOperationError.invalidName(newName)
            }
            guard FileSystem.exists(source) else { throw FileOperationError.missing(source.lastPathComponent) }
            if newName == source.lastPathComponent { return result }

            let folder = source.deletingLastPathComponent()
            var target = folder.appendingPathComponent(newName)
            var replaced: URL?

            if FileSystem.exists(target) && FileSystem.isSameItem(source, target) {
                // Only the capitalisation changes.
                if Darwin.rename(source.path, target.path) != 0 { throw FileSystem.posixError(errno, source) }
            } else {
                var replace = false
                if FileSystem.exists(target) {
                    switch resolve(source, target).choice {
                    case .replace: replace = true
                    case .keepBoth:
                        target = FileSystem.freeName(for: newName, in: folder,
                                                     isFolder: FileSystem.isDirectory(source))
                    case .skip: return result
                    case .cancel: result.cancelled = true; return result
                    }
                }
                if replace {
                    replaced = try swapIn(source, replacing: target)
                } else {
                    try FileSystem.renameExclusively(source, to: target)
                }
            }
            result.created = [target]
            result.completed = [source]
            var steps = [UndoRecord.Step(current: target, original: source)]
            if let replaced { steps.append(UndoRecord.Step(current: replaced, original: target)) }
            result.undo = UndoRecord(name: "Rename", steps: steps)
        } catch {
            result.failures.append(OperationFailure(source, error))
        }
        return result
    }

    public func moveToTrash(_ urls: [URL], isCancelled: () -> Bool = { false }) -> OperationResult {
        var result = OperationResult()
        var steps: [UndoRecord.Step] = []
        for url in urls {
            if isCancelled() { result.cancelled = true; break }
            do {
                steps.append(UndoRecord.Step(current: try trash.trash(url), original: url))
                result.completed.append(url)
            } catch {
                result.failures.append(OperationFailure(url, error))
            }
        }
        if !steps.isEmpty { result.undo = UndoRecord(name: "Move to Trash", steps: steps.reversed()) }
        return result
    }

    /// Cannot be undone. The caller must have asked the user first.
    public func deletePermanently(_ urls: [URL], isCancelled: () -> Bool = { false }) -> OperationResult {
        var result = OperationResult()
        for url in urls {
            if isCancelled() { result.cancelled = true; break }
            do {
                try FileManager.default.removeItem(at: url)
                result.completed.append(url)
            } catch {
                result.failures.append(OperationFailure(url, error))
            }
        }
        return result
    }

    /// Puts moved, renamed or trashed items back. Never overwrites: if something else now has
    /// the original name, that item is reported and left where it is.
    public func undo(
        _ record: UndoRecord,
        progress: @escaping (TransferProgress) -> Void = { _ in },
        isCancelled: @escaping () -> Bool = { false }
    ) -> OperationResult {
        var result = OperationResult()
        for step in record.steps {
            if isCancelled() { result.cancelled = true; break }
            let name = step.original.lastPathComponent
            progress(TransferProgress(currentName: name, completedBytes: 0, totalBytes: 0))
            do {
                guard FileSystem.exists(step.current) else {
                    throw FileOperationError.missing(step.current.lastPathComponent)
                }
                let folder = step.original.deletingLastPathComponent()
                if FileSystem.exists(step.original) {
                    guard FileSystem.isSameItem(step.current, step.original),
                          Darwin.rename(step.current.path, step.original.path) == 0 else {
                        throw FileOperationError.alreadyExists(name)
                    }
                } else if FileSystem.isSameVolume(step.current, folder) {
                    try FileSystem.renameExclusively(step.current, to: step.original)
                } else {
                    let staging = folder.appendingPathComponent(".th-partial-\(UUID().uuidString)")
                    do {
                        try FileCopier.copy(step.current, to: staging, isCancelled: isCancelled, onBytes: { _ in })
                        try FileCopier.verify(step.current, matches: staging)
                        try FileSystem.renameExclusively(staging, to: step.original)
                    } catch {
                        try? FileManager.default.removeItem(at: staging)
                        throw error
                    }
                    try FileManager.default.removeItem(at: step.current)
                }
                result.created.append(step.original)
            } catch FileOperationError.cancelled {
                result.cancelled = true
                break
            } catch {
                result.failures.append(OperationFailure(step.original, error))
            }
        }
        return result
    }
}
