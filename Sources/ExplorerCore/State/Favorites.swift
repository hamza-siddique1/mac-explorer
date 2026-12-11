import Foundation

/// The folders listed in the sidebar.
public struct Favorites: Codable, Equatable, Sendable {
    public private(set) var paths: [String]

    public init(paths: [String]) { self.paths = paths }

    public static func standard(home: URL) -> Favorites {
        let inHome = ["Desktop", "Documents", "Downloads"].map { home.appendingPathComponent($0).path }
        return Favorites(paths: [home.path] + inHome + ["/Applications"])
    }

    public var urls: [URL] { paths.map { URL(fileURLWithPath: $0) } }

    public func contains(_ url: URL) -> Bool { paths.contains(url.path) }

    public mutating func add(_ url: URL) {
        if !contains(url) { paths.append(url.path) }
    }

    public mutating func remove(_ url: URL) {
        paths.removeAll { $0 == url.path }
    }
}
