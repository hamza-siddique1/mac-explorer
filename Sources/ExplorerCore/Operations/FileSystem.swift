import Foundation

/// Where deleted and replaced items go. Tests substitute a temporary folder.
public protocol Trashing {
    /// Moves the item to the Trash and returns where it ended up.
    func trash(_ url: URL) throws -> URL
}

public struct SystemTrash: Trashing {
    public init() {}

    public func trash(_ url: URL) throws -> URL {
        var result: NSURL?
        try FileManager.default.trashItem(at: url, resultingItemURL: &result)
        guard let result else { throw FileOperationError.message("The Trash did not report where the item went.") }
        return result as URL
    }
}

public enum FileOperationError: LocalizedError, Equatable {
    case intoItself(String)
    case alreadyExists(String)
    case missing(String)
    case invalidName(String)
    case cancelled
    case message(String)

    public var errorDescription: String? {
        switch self {
        case .intoItself(let name): return "“\(name)” cannot be moved or copied into itself."
        case .alreadyExists(let name): return "An item named “\(name)” already exists."
        case .missing(let name): return "“\(name)” no longer exists."
        case .invalidName(let name): return "“\(name)” is not a valid name."
        case .cancelled: return "The operation was cancelled."
        case .message(let text): return text
        }
    }
}

enum FileSystem {
    /// Unlike `fileExists`, also true for a link that points nowhere.
    static func exists(_ url: URL) -> Bool {
        var info = stat()
        return lstat(url.path, &info) == 0
    }

    static func isSameItem(_ a: URL, _ b: URL) -> Bool {
        var x = stat(), y = stat()
        guard lstat(a.path, &x) == 0, lstat(b.path, &y) == 0 else { return false }
        return x.st_dev == y.st_dev && x.st_ino == y.st_ino
    }

    static func isSameVolume(_ item: URL, _ folder: URL) -> Bool {
        var x = stat(), y = stat()
        guard lstat(item.path, &x) == 0, stat(folder.path, &y) == 0 else { return false }
        return x.st_dev == y.st_dev
    }

    /// True if `folder` is `item` or lies anywhere inside it, however it is spelled or linked.
    static func isFolder(_ folder: URL, inside item: URL) -> Bool {
        var current = folder.resolvingSymlinksInPath()
        if let real = realpath(folder.path, nil) {
            current = URL(fileURLWithPath: String(cString: real))
            free(real)
        }
        while true {
            if isSameItem(current, item) { return true }
            if current.path == "/" { return false }
            current = current.deletingLastPathComponent()
        }
    }

    /// Renames without ever replacing an existing item. Both paths must be on one volume.
    static func renameExclusively(_ from: URL, to: URL) throws {
        if renamex_np(from.path, to.path, UInt32(RENAME_EXCL)) == 0 { return }
        var code = errno
        if code == ENOTSUP {
            if exists(to) { throw FileOperationError.alreadyExists(to.lastPathComponent) }
            if rename(from.path, to.path) == 0 { return }
            code = errno
        }
        if code == EEXIST { throw FileOperationError.alreadyExists(to.lastPathComponent) }
        throw posixError(code, from)
    }

    static func posixError(_ code: Int32, _ url: URL) -> Error {
        if code == EXDEV { return POSIXError(.EXDEV) }
        return FileOperationError.message("“\(url.lastPathComponent)”: \(String(cString: strerror(code))).")
    }

    /// "report.txt" → "report (2).txt", using the first number that is free.
    static func freeName(for name: String, in folder: URL, isFolder: Bool) -> URL {
        let first = folder.appendingPathComponent(name)
        if !exists(first) { return first }
        let ext = isFolder ? "" : (name as NSString).pathExtension
        let stem = ext.isEmpty ? name : (name as NSString).deletingPathExtension
        var number = 2
        while true {
            let candidate = folder.appendingPathComponent(
                ext.isEmpty ? "\(stem) (\(number))" : "\(stem) (\(number)).\(ext)")
            if !exists(candidate) { return candidate }
            number += 1
        }
    }

    static func isDirectory(_ url: URL) -> Bool {
        var info = stat()
        return lstat(url.path, &info) == 0 && info.st_mode & S_IFMT == S_IFDIR
    }

    /// Total bytes of an item, for progress display.
    static func byteSize(_ url: URL, isCancelled: () -> Bool) -> Int64 {
        var info = stat()
        guard lstat(url.path, &info) == 0 else { return 0 }
        if info.st_mode & S_IFMT != S_IFDIR { return Int64(info.st_size) }
        var total: Int64 = 0
        let walker = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey])
        while let child = walker?.nextObject() as? URL, !isCancelled() {
            total += Int64((try? child.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
        }
        return total
    }
}
