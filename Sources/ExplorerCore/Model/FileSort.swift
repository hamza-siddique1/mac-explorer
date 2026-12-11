import Foundation

public enum SortKey: String, Codable, Sendable {
    case name, modified, type, size
}

public struct FileSort: Equatable, Codable, Sendable {
    public var key: SortKey
    public var ascending: Bool

    public init(key: SortKey = .name, ascending: Bool = true) {
        self.key = key
        self.ascending = ascending
    }

    /// Sorts the items. Folders always come first, whatever the direction.
    public func sorted(_ items: [FileItem]) -> [FileItem] {
        items.sorted { a, b in
            if a.isFolder != b.isFolder { return a.isFolder }
            var order = compare(a, b)
            // Ties fall back to the name so the order is stable.
            if order == .orderedSame { order = a.name.localizedStandardCompare(b.name) }
            return order == (ascending ? .orderedAscending : .orderedDescending)
        }
    }

    private func compare(_ a: FileItem, _ b: FileItem) -> ComparisonResult {
        switch key {
        case .name:
            return a.name.localizedStandardCompare(b.name)
        case .type:
            return a.type.localizedStandardCompare(b.type)
        case .modified:
            return Self.order(a.modified ?? .distantPast, b.modified ?? .distantPast)
        case .size:
            return Self.order(a.size ?? -1, b.size ?? -1)
        }
    }

    private static func order<T: Comparable>(_ a: T, _ b: T) -> ComparisonResult {
        a < b ? .orderedAscending : (a > b ? .orderedDescending : .orderedSame)
    }
}
