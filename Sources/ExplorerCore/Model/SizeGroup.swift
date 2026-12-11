/// The headings shown when the Columns view is sorted by size, as in Finder.
public enum SizeGroup {
    private static let limits: [(Int64, String)] = [
        (100, "Under 100 bytes"),
        (1_000, "From 100 bytes to 1 KB"),
        (10_000, "From 1 KB to 10 KB"),
        (100_000, "From 10 KB to 100 KB"),
        (1_000_000, "From 100 KB to 1 MB"),
        (10_000_000, "From 1 MB to 10 MB"),
        (100_000_000, "From 10 MB to 100 MB"),
        (1_000_000_000, "From 100 MB to 1 GB"),
    ]

    public static func title(for item: FileItem) -> String {
        guard !item.isFolder, let size = item.size else { return "Folders" }
        return limits.first { size < $0.0 }?.1 ?? "Over 1 GB"
    }

    /// The heading to draw above `items[index]`, if it starts a new group.
    public static func heading(at index: Int, in items: [FileItem]) -> String? {
        let own = title(for: items[index])
        return index > 0 && title(for: items[index - 1]) == own ? nil : own
    }
}
