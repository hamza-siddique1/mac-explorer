import Foundation

public enum PathInput {
    public enum Result: Equatable {
        case folder(URL)
        case file(URL)
        case notFound
    }

    /// Interprets what was typed into the address bar. Relative paths start at `base`.
    public static func resolve(_ text: String, relativeTo base: URL) -> Result {
        var path = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !path.isEmpty else { return .notFound }
        path = (path as NSString).expandingTildeInPath
        if !path.hasPrefix("/") { path = (base.path as NSString).appendingPathComponent(path) }

        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) else { return .notFound }
        let url = URL(fileURLWithPath: path, isDirectory: isDirectory.boolValue).standardizedFileURL
        return isDirectory.boolValue ? .folder(url) : .file(url)
    }

    /// The path from the disk root down to `url`, for the breadcrumb bar.
    public static func breadcrumbs(for url: URL) -> [URL] {
        var result = [url.standardizedFileURL]
        while let first = result.first, first.path != "/" {
            result.insert(first.deletingLastPathComponent().standardizedFileURL, at: 0)
        }
        return result
    }
}
