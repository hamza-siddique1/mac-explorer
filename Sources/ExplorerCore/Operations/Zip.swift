import Foundation

public enum ZipError: LocalizedError {
    case compressFailed(String), extractFailed(String)

    public var errorDescription: String? {
        switch self {
        case .compressFailed(let name): return "Could not compress “\(name)”."
        case .extractFailed(let name): return "Could not extract “\(name)”. It may be damaged or password protected."
        }
    }
}

/// ZIP files, using the tools built into macOS. Both work in a hidden staging item first,
/// so nothing is overwritten and a cancelled or failed run leaves nothing behind.
extension FileOperations {
    /// Compresses items from one folder into a new ZIP beside them.
    public func compress(_ urls: [URL], isCancelled: () -> Bool = { false }) -> OperationResult {
        var result = OperationResult()
        guard let first = urls.first else { return result }
        let folder = first.deletingLastPathComponent()
        let name = urls.count == 1 ? first.lastPathComponent + ".zip" : "Archive.zip"
        let staging = folder.appendingPathComponent(".th-partial-\(UUID().uuidString).zip")
        defer { try? FileManager.default.removeItem(at: staging) }
        do {
            // "./" keeps a name starting with "-" from being read as an option.
            let arguments = ["-r", "-q", "-y", staging.path] + urls.map { "./" + $0.lastPathComponent }
            guard try Self.runTool("/usr/bin/zip", arguments, in: folder, isCancelled: isCancelled) else {
                throw ZipError.compressFailed(first.lastPathComponent)
            }
            let target = FileSystem.freeName(for: name, in: folder, isFolder: false)
            try FileSystem.renameExclusively(staging, to: target)
            result.created = [target]
            result.completed = urls
        } catch FileOperationError.cancelled {
            result.cancelled = true
        } catch {
            result.failures.append(OperationFailure(first, error))
        }
        return result
    }

    /// Extracts each ZIP beside itself. A ZIP holding one item gives that item;
    /// otherwise the contents go into a folder named after the ZIP.
    public func extract(_ archives: [URL], isCancelled: () -> Bool = { false }) -> OperationResult {
        var result = OperationResult()
        for archive in archives {
            let folder = archive.deletingLastPathComponent()
            let staging = folder.appendingPathComponent(".th-partial-\(UUID().uuidString)")
            defer { try? FileManager.default.removeItem(at: staging) }
            do {
                try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: false)
                guard try Self.runTool("/usr/bin/ditto", ["-x", "-k", archive.path, staging.path],
                                       in: folder, isCancelled: isCancelled) else {
                    throw ZipError.extractFailed(archive.lastPathComponent)
                }
                let contents = try FileManager.default.contentsOfDirectory(atPath: staging.path)
                    .filter { $0 != "__MACOSX" }
                let single = contents.count == 1 ? staging.appendingPathComponent(contents[0]) : nil
                let source = single ?? staging
                let name = single?.lastPathComponent ?? archive.deletingPathExtension().lastPathComponent
                let target = FileSystem.freeName(for: name, in: folder, isFolder: FileSystem.isDirectory(source))
                try FileSystem.renameExclusively(source, to: target)
                result.created.append(target)
                result.completed.append(archive)
            } catch FileOperationError.cancelled {
                result.cancelled = true
                break
            } catch {
                result.failures.append(OperationFailure(archive, error))
            }
        }
        return result
    }

    /// Returns whether the tool succeeded; stops it if the user cancels.
    private static func runTool(_ path: String, _ arguments: [String], in folder: URL,
                                isCancelled: () -> Bool) throws -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.currentDirectoryURL = folder
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        while process.isRunning {
            if isCancelled() {
                process.terminate()
                process.waitUntilExit()
                throw FileOperationError.cancelled
            }
            Thread.sleep(forTimeInterval: 0.05)
        }
        return process.terminationStatus == 0
    }
}
