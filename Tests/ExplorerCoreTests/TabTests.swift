import Foundation
import Testing
@testable import ExplorerCore

private func tab(_ path: String) -> TabState { TabState(folder: URL(fileURLWithPath: path)) }

private func threeTabs() -> TabList {
    var list = TabList(tab("/a"))
    list.open(tab("/b"))
    list.open(tab("/c"))
    return list
}

@Suite struct TabTests {
    @Test func newTabOpensNextToTheActiveOne() {
        var list = threeTabs()
        list.activate(0)
        list.open(tab("/d"))
        #expect(list.tabs.map(\.title) == ["a", "d", "b", "c"])
        #expect(list.active.title == "d")
    }

    @Test(arguments: [(active: 1, close: 0, expected: "b"), (1, 1, "c"), (2, 2, "b"), (0, 2, "a")])
    func closingKeepsASensibleTabActive(active: Int, close: Int, expected: String) {
        var list = threeTabs()
        list.activate(active)
        let closed = list.close(close)
        #expect(closed)
        #expect(list.active.title == expected)
    }

    @Test func lastTabStays() {
        var list = TabList(tab("/a"))
        let closed = list.close(0)
        #expect(!closed)
        #expect(list.tabs.count == 1)
    }

    @Test func cyclingWraps() {
        var list = threeTabs()
        list.cycle(by: 1)
        #expect(list.active.title == "a")
        list.cycle(by: -1)
        #expect(list.active.title == "c")
    }

    @Test func eachTabHasItsOwnHistoryAndSort() {
        var list = threeTabs()
        list.active.history.visit(URL(fileURLWithPath: "/c/deeper"))
        list.active.sort = FileSort(key: .size, ascending: false)
        list.activate(0)
        #expect(!list.active.history.canGoBack)
        #expect(list.active.sort == FileSort())
        list.activate(2)
        #expect(list.active.history.canGoBack)
        #expect(list.active.sort.key == .size)
    }
}
