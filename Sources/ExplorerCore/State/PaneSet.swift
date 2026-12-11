import Foundation

public enum PaneLayout: String, CaseIterable, Sendable {
    case single, sideBySide, stacked, grid

    public var paneCount: Int {
        switch self {
        case .single: return 1
        case .sideBySide, .stacked: return 2
        case .grid: return 4
        }
    }
}

/// How many panes there are, how they are arranged, and which were used last.
public struct PaneSet: Equatable, Sendable {
    public private(set) var layout = PaneLayout.single
    public private(set) var count = 1
    /// Pane numbers, most recently used first. The first one is the active pane.
    private var recent = [0]

    public init() {}

    /// Restores a saved arrangement. Values that do not fit together are corrected.
    public init(layout: PaneLayout, count: Int, active: Int) {
        // Three panes only happen as a grid with one pane closed.
        if layout == .grid && count == 3 {
            self.count = 3
        } else {
            self.count = layout.paneCount
        }
        self.layout = layout
        recent = Array(0..<self.count)
        activate(active)
    }

    public var active: Int { recent[0] }

    /// The pane that "Copy to other pane" targets: the one used before the active one.
    public var other: Int? { recent.count > 1 ? recent[1] : nil }

    public mutating func activate(_ index: Int) {
        guard index >= 0, index < count else { return }
        recent.removeAll { $0 == index }
        recent.insert(index, at: 0)
    }

    public mutating func cycle(by offset: Int) {
        activate(((active + offset) % count + count) % count)
    }

    /// Changes the arrangement. Returns the old numbers of the panes that stay, in their new
    /// order; any further panes are new. When panes must go, the least recently used go first.
    @discardableResult
    public mutating func setLayout(_ new: PaneLayout) -> [Int] {
        let kept = recent.prefix(new.paneCount).sorted()
        recent = recent.compactMap { kept.firstIndex(of: $0) }
        recent += Array(kept.count..<new.paneCount)
        layout = new
        count = new.paneCount
        return kept
    }

    /// Returns false for the only pane. Three panes are shown as a grid with one wide pane.
    @discardableResult
    public mutating func close(_ index: Int) -> Bool {
        guard count > 1, index >= 0, index < count else { return false }
        recent.removeAll { $0 == index }
        recent = recent.map { $0 > index ? $0 - 1 : $0 }
        count -= 1
        switch count {
        case 1: layout = .single
        case 2: layout = layout == .stacked ? .stacked : .sideBySide
        default: layout = .grid
        }
        return true
    }
}
