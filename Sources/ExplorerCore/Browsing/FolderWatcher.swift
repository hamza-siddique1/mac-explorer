import CoreServices
import Foundation

/// Calls `onChange` on the main queue when something directly inside a folder changes.
public final class FolderWatcher {
    private var stream: FSEventStreamRef?
    private let path: String
    private let onChange: () -> Void

    public init(folder: URL, onChange: @escaping () -> Void) {
        // FSEvents reports real paths (/private/tmp, not /tmp).
        if let real = realpath(folder.path, nil) {
            path = String(cString: real)
            free(real)
        } else {
            path = folder.path
        }
        self.onChange = onChange
        start()
    }

    deinit { stop() }

    private func start() {
        var context = FSEventStreamContext()
        context.info = Unmanaged.passUnretained(self).toOpaque()
        let callback: FSEventStreamCallback = { _, info, count, paths, flags, _ in
            guard let info else { return }
            let watcher = Unmanaged<FolderWatcher>.fromOpaque(info).takeUnretainedValue()
            let changed = unsafeBitCast(paths, to: NSArray.self) as? [String] ?? []
            let mustRescan = (0..<count).contains {
                flags[$0] & UInt32(kFSEventStreamEventFlagMustScanSubDirs | kFSEventStreamEventFlagRootChanged) != 0
            }
            if mustRescan || changed.contains(where: watcher.concerns) { watcher.onChange() }
        }
        let options = kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagUseCFTypes
            | kFSEventStreamCreateFlagWatchRoot | kFSEventStreamCreateFlagNoDefer
        guard let stream = FSEventStreamCreate(
            nil, callback, &context, [path] as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 0.3,
            FSEventStreamCreateFlags(options)) else { return }
        FSEventStreamSetDispatchQueue(stream, .main)
        FSEventStreamStart(stream)
        self.stream = stream
    }

    private func stop() {
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        self.stream = nil
    }

    /// FSEvents is recursive; changes deeper down do not affect this listing.
    private func concerns(_ changed: String) -> Bool {
        let changed = changed.hasSuffix("/") ? String(changed.dropLast()) : changed
        return changed == path || (changed as NSString).deletingLastPathComponent == path
    }
}
