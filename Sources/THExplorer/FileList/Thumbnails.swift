import AppKit
import ExplorerCore
import QuickLookThumbnailing

/// Previews of pictures, PDFs, videos and documents, made by macOS Quick Look.
final class Thumbnails {
    static let shared = Thumbnails()
    private let cache = NSCache<NSString, NSImage>()

    /// A changed file gets a new key, so its preview is made again.
    func key(for item: FileItem, size: CGFloat) -> String {
        "\(item.url.path)|\(item.modified.map { "\($0.timeIntervalSince1970)" } ?? "")|\(Int(size))"
    }

    func cached(_ key: String) -> NSImage? { cache.object(forKey: key as NSString) }

    /// Calls `done` on the main thread, only if there is a preview.
    func load(_ url: URL, size: CGFloat, key: String, done: @escaping (NSImage) -> Void) {
        let request = QLThumbnailGenerator.Request(
            fileAt: url, size: CGSize(width: size, height: size),
            scale: NSScreen.main?.backingScaleFactor ?? 2, representationTypes: .thumbnail)
        QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { [weak self] result, _ in
            guard let image = result?.nsImage else { return }
            DispatchQueue.main.async {
                self?.cache.setObject(image, forKey: key as NSString)
                done(image)
            }
        }
    }
}
