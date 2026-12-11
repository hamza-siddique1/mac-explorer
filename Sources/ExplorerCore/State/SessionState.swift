import Foundation

/// Everything that is restored when the app is opened again.
public struct SessionState: Codable, Equatable, Sendable {
    public struct Tab: Codable, Equatable, Sendable {
        public var path: String
        /// Missing in sessions saved by earlier versions.
        public var zoom: Double?
        public var view: String?
        public var sortKey: String
        public var ascending: Bool

        public init(_ tab: TabState) {
            zoom = tab.zoom
            view = tab.viewMode.rawValue
            path = tab.history.current.path
            sortKey = tab.sort.key.rawValue
            ascending = tab.sort.ascending
        }

        public var state: TabState {
            TabState(folder: SessionState.existingFolder(path),
                     sort: FileSort(key: SortKey(rawValue: sortKey) ?? .name, ascending: ascending),
                     zoom: Zoom.step(zoom ?? 1, by: 0),
                     viewMode: view.flatMap(ViewMode.init(rawValue:)) ?? .details)
        }
    }

    public struct Pane: Codable, Equatable, Sendable {
        public var tabs: [Tab]
        public var activeTab: Int
        public var showHidden: Bool

        public init(tabs list: TabList, showHidden: Bool) {
            tabs = list.tabs.map(Tab.init)
            activeTab = list.activeIndex
            self.showHidden = showHidden
        }

        /// Nil if there are no tabs to restore.
        public var tabList: TabList? {
            guard let first = tabs.first else { return nil }
            var list = TabList(first.state)
            tabs.dropFirst().forEach { list.open($0.state) }
            list.activate(activeTab)
            return list
        }
    }

    public var layout: String
    public var activePane: Int
    public var panes: [Pane]
    /// Where each divider sits, as a fraction of its split.
    public var dividers: [Double]

    public init(layout: PaneLayout, activePane: Int, panes: [Pane], dividers: [Double]) {
        self.layout = layout.rawValue
        self.activePane = activePane
        self.panes = panes
        self.dividers = dividers
    }

    /// The saved folder, or its nearest parent that still exists.
    public static func existingFolder(_ path: String) -> URL {
        var url = URL(fileURLWithPath: path, isDirectory: true)
        var isFolder: ObjCBool = false
        while url.path != "/" {
            if FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder), isFolder.boolValue { break }
            url = url.deletingLastPathComponent()
        }
        return URL(fileURLWithPath: url.path)
    }
}
