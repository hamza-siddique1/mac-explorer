import Foundation

/// A recursive copy with progress and cancellation, built on copyfile(3).
/// Keeps permissions, dates and extended attributes; copies links as links.
enum FileCopier {
    private final class Context {
        var finishedBytes: Int64 = 0
        var failure: Error?
        var cancelled = false
        let isCancelled: () -> Bool
        let onBytes: (Int64) -> Void

        init(isCancelled: @escaping () -> Bool, onBytes: @escaping (Int64) -> Void) {
            self.isCancelled = isCancelled
            self.onBytes = onBytes
        }
    }

    /// `destination` must not exist. On failure a partial copy may be left for the caller to remove.
    static func copy(_ source: URL, to destination: URL,
                     isCancelled: @escaping () -> Bool, onBytes: @escaping (Int64) -> Void) throws {
        if isCancelled() { throw FileOperationError.cancelled }
        let context = Context(isCancelled: isCancelled, onBytes: onBytes)
        let state = copyfile_state_alloc()
        defer { copyfile_state_free(state) }

        let callback: copyfile_callback_t = { what, stage, state, source, _, info in
            let context = Unmanaged<Context>.fromOpaque(info!).takeUnretainedValue()
            if context.isCancelled() {
                context.cancelled = true
                return COPYFILE_QUIT
            }
            if stage == COPYFILE_ERR || what == COPYFILE_RECURSE_ERROR {
                let code = errno
                let path = source.map { String(cString: $0) } ?? ""
                context.failure = FileSystem.posixError(code, URL(fileURLWithPath: path))
                return COPYFILE_QUIT
            }
            if what == COPYFILE_COPY_DATA && stage == COPYFILE_PROGRESS {
                var copied: off_t = 0
                copyfile_state_get(state, UInt32(COPYFILE_STATE_COPIED), &copied)
                context.onBytes(context.finishedBytes + Int64(copied))
            }
            if what == COPYFILE_RECURSE_FILE && stage == COPYFILE_FINISH, let source {
                var info = stat()
                if lstat(source, &info) == 0 { context.finishedBytes += Int64(info.st_size) }
                context.onBytes(context.finishedBytes)
            }
            return COPYFILE_CONTINUE
        }
        let pointer = Unmanaged.passUnretained(context).toOpaque()
        copyfile_state_set(state, UInt32(COPYFILE_STATE_STATUS_CB), unsafeBitCast(callback, to: UnsafeRawPointer.self))
        copyfile_state_set(state, UInt32(COPYFILE_STATE_STATUS_CTX), pointer)

        let flags = COPYFILE_ALL | COPYFILE_RECURSIVE | COPYFILE_NOFOLLOW | COPYFILE_EXCL | COPYFILE_CLONE
        let result = withExtendedLifetime(context) {
            copyfile(source.path, destination.path, state, copyfile_flags_t(flags))
        }
        let code = errno
        if context.cancelled { throw FileOperationError.cancelled }
        if let failure = context.failure { throw failure }
        if result != 0 { throw FileSystem.posixError(code, source) }
    }

    /// Confirms that everything in `source` arrived, before a move deletes the original.
    static func verify(_ source: URL, matches copy: URL) throws {
        let incomplete = FileOperationError.message(
            "The copy of “\(source.lastPathComponent)” is incomplete, so the original was kept.")
        var a = stat(), b = stat()
        guard lstat(source.path, &a) == 0, lstat(copy.path, &b) == 0,
              a.st_mode & S_IFMT == b.st_mode & S_IFMT else { throw incomplete }
        switch a.st_mode & S_IFMT {
        case S_IFREG:
            if a.st_size != b.st_size { throw incomplete }
        case S_IFDIR:
            for name in try FileManager.default.contentsOfDirectory(atPath: source.path) {
                try verify(source.appendingPathComponent(name), matches: copy.appendingPathComponent(name))
            }
        default:
            break
        }
    }
}
