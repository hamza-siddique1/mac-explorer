import Foundation

/// What one tab remembers.
public struct TabState: Equatable, Sendable {
    public var history: NavigationHistory
    public var sort: FileSort
    public var selection: [URL] = []
    public var zoom: Double
    public var viewMode: ViewMode

    public init(folder: URL, sort: FileSort = FileSort(), zoom: Double = 1, viewMode: ViewMode = .details) {
        self.viewMode = viewMode
        self.zoom = zoom
        history = NavigationHistory(folder)
        self.sort = sort
    }

    public var title: String {
        history.current.path == "/" ? "Macintosh HD" : history.current.lastPathComponent
    }
}

/// The tabs of one pane. There is always at least one.
public struct TabList: Equatable, Sendable {
    public private(set) var tabs: [TabState]
    public private(set) var activeIndex = 0

    public init(_ first: TabState) { tabs = [first] }

    public var active: TabState {
        get { tabs[activeIndex] }
        set { tabs[activeIndex] = newValue }
    }

    /// Opens a tab to the right of the active one and switches to it.
    public mutating func open(_ tab: TabState) {
        activeIndex += 1
        tabs.insert(tab, at: activeIndex)
    }

    public mutating func activate(_ index: Int) {
        if tabs.indices.contains(index) { activeIndex = index }
    }

    /// Switches by `offset` tabs, wrapping around at the ends.
    public mutating func cycle(by offset: Int) {
        activeIndex = ((activeIndex + offset) % tabs.count + tabs.count) % tabs.count
    }

    /// Returns false for the last tab, which cannot be closed here.
    @discardableResult
    public mutating func close(_ index: Int) -> Bool {
        guard tabs.count > 1, tabs.indices.contains(index) else { return false }
        tabs.remove(at: index)
        if index < activeIndex || activeIndex == tabs.count { activeIndex -= 1 }
        return true
    }
}
