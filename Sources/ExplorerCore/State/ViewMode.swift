/// How a tab shows its files, as in Explorer's View menu.
public enum ViewMode: String, CaseIterable, Sendable {
    case extraLargeIcons, largeIcons, mediumIcons, smallIcons, list, details

    public var title: String {
        switch self {
        case .extraLargeIcons: return "Extra Large Icons"
        case .largeIcons: return "Large Icons"
        case .mediumIcons: return "Medium Icons"
        case .smallIcons: return "Small Icons"
        case .list: return "List"
        case .details: return "Details"
        }
    }

    /// Icon size in points at normal zoom.
    public var iconSize: Double {
        switch self {
        case .extraLargeIcons: return 192
        case .largeIcons: return 96
        case .mediumIcons: return 48
        case .smallIcons, .list, .details: return 16
        }
    }

    /// Big icons have the name underneath and show a preview of the file.
    public var showsPreviews: Bool { iconSize >= 48 }
}
