import AppKit
import ExplorerCore

extension PaneViewController {
    @objc func newTab(_ sender: Any?) {
        openTab(TabState(folder: currentFolder, sort: list.sort, zoom: tabs.active.zoom,
                         viewMode: tabs.active.viewMode))
    }

    @objc func openInNewTab(_ sender: Any?) {
        guard let folder = list.selectedItems.first(where: \.isFolder) else { return }
        openTab(TabState(folder: folder.url, sort: list.sort, zoom: tabs.active.zoom,
                         viewMode: tabs.active.viewMode))
    }

    /// Cmd+W. With a single tab left it closes the pane, or the window if it is the only pane.
    @objc func closeTab(_ sender: Any?) { closeTab(at: tabs.activeIndex) }

    @objc func showNextTab(_ sender: Any?) { switchTab { $0.cycle(by: 1) } }
    @objc func showPreviousTab(_ sender: Any?) { switchTab { $0.cycle(by: -1) } }

    func openTab(_ tab: TabState) { switchTab { $0.open(tab) } }

    func selectTab(_ index: Int) {
        if index != tabs.activeIndex { switchTab { $0.activate(index) } }
    }

    func closeTab(at index: Int) {
        guard tabs.tabs.count > 1 else {
            workspace?.close(self)
            return
        }
        if index == tabs.activeIndex {
            switchTab { $0.close(index) }
        } else {
            tabs.close(index)
            updateTabBar()
        }
    }

    /// Saves what the current tab shows, applies the change, and shows the new active tab.
    private func switchTab(_ change: (inout TabList) -> Void) {
        tabs.active.sort = list.sort
        tabs.active.selection = list.selectedItems.map(\.url)
        let before = tabs
        change(&tabs)
        guard tabs != before else { return }
        list.clear()
        list.apply(tabs.active.sort)
        list.apply(zoom: tabs.active.zoom)
        list.apply(viewMode: tabs.active.viewMode)
        showCurrentFolder(selecting: tabs.active.selection)
        focusList()
    }

    func updateTabBar() {
        tabBar.show(tabs.tabs.map(\.title), active: tabs.activeIndex)
    }
}
