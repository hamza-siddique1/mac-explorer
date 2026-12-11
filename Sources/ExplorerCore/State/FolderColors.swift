import Foundation

public enum FolderColor: String, CaseIterable, Codable, Sendable {
    case red, orange, yellow, green, teal, purple, pink, gray

    public var title: String { rawValue.capitalized }
}

/// The colors the user gave to folders, by path. The folders themselves are not changed.
public struct FolderColors: Codable, Equatable, Sendable {
    private var colors: [String: String] = [:]

    public init() {}

    public func color(of url: URL) -> FolderColor? {
        colors[url.path].flatMap(FolderColor.init(rawValue:))
    }

    /// Nil goes back to the normal folder.
    public mutating func set(_ color: FolderColor?, for url: URL) {
        colors[url.path] = color?.rawValue
    }

    /// Keeps colors with a folder, and the folders inside it, when it is renamed or moved.
    public mutating func move(from: URL, to: URL) {
        for (path, color) in inside(from) {
            colors[path] = nil
            colors[to.path + path.dropFirst(from.path.count)] = color
        }
    }

    public mutating func remove(_ url: URL) {
        for path in inside(url).keys { colors[path] = nil }
    }

    private func inside(_ url: URL) -> [String: String] {
        colors.filter { $0.key == url.path || $0.key.hasPrefix(url.path + "/") }
    }
}
