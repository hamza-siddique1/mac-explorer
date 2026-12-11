import Foundation
import Testing
@testable import ExplorerCore

@Suite struct ViewModeTests {
    @Test func eachTabKeepsItsViewWhenSaved() {
        var tabs = TabList(TabState(folder: URL(fileURLWithPath: "/")))
        tabs.open(TabState(folder: URL(fileURLWithPath: "/"), viewMode: .largeIcons))
        let restored = SessionState.Pane(tabs: tabs, showHidden: false).tabList
        #expect(restored?.tabs.map(\.viewMode) == [.details, .largeIcons])
    }

    @Test func sessionsSavedBeforeViewsOpenInDetails() throws {
        let old = Data(#"{"path":"/","sortKey":"name","ascending":true}"#.utf8)
        #expect(try JSONDecoder().decode(SessionState.Tab.self, from: old).state.viewMode == .details)
    }
}
