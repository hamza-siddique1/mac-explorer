import Foundation
import Testing
@testable import ExplorerCore

@Suite struct ZoomTests {
    @Test func stepsStopAtBothEnds() {
        #expect(Zoom.step(1, by: 1) == 1.15)
        #expect(Zoom.step(1, by: -1) == 0.9)
        #expect(Zoom.step(2.5, by: 1) == 2.5)
        #expect(Zoom.step(0.75, by: -1) == 0.75)
    }

    @Test func eachTabKeepsItsZoomWhenSaved() {
        var tabs = TabList(TabState(folder: URL(fileURLWithPath: "/")))
        tabs.open(TabState(folder: URL(fileURLWithPath: "/"), zoom: 1.5))
        let restored = SessionState.Pane(tabs: tabs, showHidden: false).tabList
        #expect(restored?.tabs.map(\.zoom) == [1, 1.5])
    }

    @Test func sessionsSavedBeforeZoomStillLoad() throws {
        let old = Data(#"{"path":"/","sortKey":"name","ascending":true}"#.utf8)
        #expect(try JSONDecoder().decode(SessionState.Tab.self, from: old).state.zoom == 1)
    }
}
