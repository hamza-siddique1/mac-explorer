import Foundation
import Testing
@testable import ExplorerCore

private func temporaryFolder() throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("th-state-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return URL(fileURLWithPath: url.path)
}

@Suite struct SessionTests {
    @Test func savedStateComesBack() throws {
        let folder = try temporaryFolder()
        var tabs = TabList(TabState(folder: folder))
        tabs.open(TabState(folder: URL(fileURLWithPath: "/"), sort: FileSort(key: .size, ascending: false)))
        tabs.activate(0)
        let saved = SessionState(layout: .sideBySide, activePane: 1,
                                 panes: [.init(tabs: tabs, showHidden: true), .init(tabs: tabs, showHidden: false)],
                                 dividers: [0.3])
        let store = JSONStore<SessionState>(file: folder.appendingPathComponent("sub/session.json"))
        try store.save(saved)
        let loaded = try #require(store.load())
        #expect(loaded == saved)

        let restored = try #require(loaded.panes[0].tabList)
        #expect(restored.activeIndex == 0)
        #expect(restored.tabs.map(\.history.current.path) == [folder.path, "/"])
        #expect(restored.tabs[1].sort == FileSort(key: .size, ascending: false))
    }

    @Test func damagedOrMissingFileIsIgnored() throws {
        let file = try temporaryFolder().appendingPathComponent("session.json")
        let store = JSONStore<SessionState>(file: file)
        #expect(store.load() == nil)
        try Data("not json".utf8).write(to: file)
        #expect(store.load() == nil)
    }

    @Test func missingFolderFallsBackToItsParent() throws {
        let folder = try temporaryFolder()
        let gone = folder.appendingPathComponent("deleted/deeper")
        #expect(SessionState.existingFolder(gone.path).path == folder.path)
    }

    @Test(arguments: [(PaneLayout.grid, 3, 3), (.grid, 4, 4), (.grid, 9, 4), (.stacked, 0, 2), (.single, 4, 1)])
    func paneCountIsCorrected(layout: PaneLayout, saved: Int, expected: Int) {
        #expect(PaneSet(layout: layout, count: saved, active: 0).count == expected)
    }

    @Test func activePaneIsRestoredIfItExists() {
        #expect(PaneSet(layout: .grid, count: 4, active: 2).active == 2)
        #expect(PaneSet(layout: .sideBySide, count: 2, active: 7).active == 0)
    }

    @Test func favouritesCanBeAddedOnceAndRemoved() throws {
        let folder = try temporaryFolder()
        var favorites = Favorites.standard(home: folder)
        let count = favorites.paths.count
        let extra = folder.appendingPathComponent("Projects")
        favorites.add(extra)
        favorites.add(extra)
        #expect(favorites.paths.count == count + 1)

        let store = JSONStore<Favorites>(file: folder.appendingPathComponent("favorites.json"))
        try store.save(favorites)
        #expect(store.load() == favorites)

        favorites.remove(extra)
        #expect(!favorites.contains(extra))
    }
}
