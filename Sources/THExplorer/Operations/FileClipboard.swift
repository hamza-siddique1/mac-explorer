import AppKit

/// Files on the system pasteboard. "Cut" only remembers the intention; nothing moves until Paste.
final class FileClipboard {
    static let shared = FileClipboard()
    static let changed = Notification.Name("FileClipboardChanged")

    private let pasteboard = NSPasteboard.general
    private var cutPaths: Set<String> = []
    private var cutChangeCount = -1

    func copy(_ urls: [URL]) {
        write(urls)
        cutPaths = []
        notify()
    }

    func cut(_ urls: [URL]) {
        write(urls)
        cutPaths = Set(urls.map(\.path))
        cutChangeCount = pasteboard.changeCount
        notify()
    }

    var urls: [URL] {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        return pasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL] ?? []
    }

    /// False once something else has been put on the pasteboard.
    var isCut: Bool { !cutPaths.isEmpty && pasteboard.changeCount == cutChangeCount }

    func isCut(_ url: URL) -> Bool { isCut && cutPaths.contains(url.path) }

    /// After pasting cut files: whatever did not move stays cut.
    func didMove(_ moved: [URL], of requested: [URL]) {
        let done = Set(moved.map(\.path))
        let remaining = requested.filter { !done.contains($0.path) }
        if remaining.isEmpty {
            pasteboard.clearContents()
            cutPaths = []
            notify()
        } else {
            cut(remaining)
        }
    }

    private func write(_ urls: [URL]) {
        pasteboard.clearContents()
        pasteboard.writeObjects(urls as [NSURL])
    }

    private func notify() { NotificationCenter.default.post(name: Self.changed, object: nil) }
}
