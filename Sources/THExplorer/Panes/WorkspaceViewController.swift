import AppKit
import ExplorerCore

/// The window's content: one to four panes with resizable dividers.
final class WorkspaceViewController: NSViewController, NSMenuItemValidation, NSToolbarDelegate {
    private var state = PaneSet()
    private var panes: [PaneViewController] = []
    private var clickMonitor: Any?
    private var focusObservation: NSKeyValueObservation?
    private var zoomMonitor: Any?
    private let layoutControl = NSSegmentedControl()
    /// Outermost split first.
    private var splits: [NSSplitView] = []
    /// Saved divider positions, applied once the window has its real size.
    private var savedDividers: [Double] = []
    private let session: SessionState?

    private static let layouts: [(PaneLayout, String, String)] = [
        (.single, "Single Pane", "rectangle"),
        (.sideBySide, "Side by Side", "rectangle.split.2x1"),
        (.stacked, "Stacked", "rectangle.split.1x2"),
        (.grid, "2×2 Grid", "rectangle.split.2x2"),
    ]

    init(session: SessionState?) {
        self.session = session
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func loadView() {
        view = NSView(frame: NSRect(x: 0, y: 0, width: 960, height: 620))
        restore()
        arrange()
    }

    private func restore() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        guard let session, let layout = PaneLayout(rawValue: session.layout), !session.panes.isEmpty else {
            panes = [makePane(home)]
            return
        }
        state = PaneSet(layout: layout, count: session.panes.count, active: session.activePane)
        panes = (0..<state.count).map { number in
            guard number < session.panes.count, let tabs = session.panes[number].tabList else { return makePane(home) }
            let pane = makePane(home)
            pane.tabs = tabs
            pane.showHidden = session.panes[number].showHidden
            return pane
        }
        savedDividers = session.dividers
    }

    /// What to save so that the next launch looks the same.
    func snapshot() -> SessionState {
        let dividers = splits.map { split -> Double in
            let first = split.arrangedSubviews[0].frame.size
            let total = split.isVertical ? split.bounds.width : split.bounds.height
            return total > 0 ? Double((split.isVertical ? first.width : first.height) / total) : 0.5
        }
        return SessionState(layout: state.layout, activePane: state.active,
                            panes: panes.map { $0.snapshot() }, dividers: dividers)
    }

    private func placeDividers(_ fractions: [Double]) {
        view.layoutSubtreeIfNeeded()
        for (number, split) in splits.enumerated() {
            let length = split.isVertical ? split.bounds.width : split.bounds.height
            let fraction = number < fractions.count ? fractions[number] : 0.5
            split.setPosition(length * fraction, ofDividerAt: 0)
            split.layoutSubtreeIfNeeded()
        }
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        guard clickMonitor == nil, let window = view.window else { return }
        // A click anywhere in a pane makes it the active one, even on its buttons.
        clickMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] in
            self?.clicked($0)
            return $0
        }
        // "+" sits on different keys across keyboards, and Cmd is accepted as well as Ctrl.
        zoomMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.zoom(with: event) == true ? nil : event
        }
        focusObservation = window.observe(\.firstResponder) { [weak self] window, _ in
            guard let self, let focused = window.firstResponder as? NSView,
                  let index = self.panes.firstIndex(where: { focused.isDescendant(of: $0.view) }) else { return }
            self.setActive(index)
        }
        placeDividers(savedDividers)
        activate(state.active)
    }

    var activePane: PaneViewController { panes[state.active] }
    var paneCount: Int { panes.count }

    /// The pane used just before `pane`.
    func otherPane(than pane: PaneViewController) -> PaneViewController? {
        let index = panes[state.active] === pane ? state.other : state.active
        return index.map { panes[$0] }
    }

    // MARK: Panes

    private func makePane(_ folder: URL) -> PaneViewController {
        let pane = PaneViewController(folder: folder)
        pane.workspace = self
        addChild(pane)
        return pane
    }

    private func activate(_ index: Int) {
        setActive(index)
        activePane.focusList()
    }

    private func setActive(_ index: Int) {
        state.activate(index)
        for (number, pane) in panes.enumerated() {
            pane.setHighlighted(panes.count > 1 && number == state.active)
        }
        activePane.updateWindowTitle()
    }

    private func zoom(with event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection([.command, .option, .control])
        guard event.window === view.window, view.window?.attachedSheet == nil,
              modifiers == .control || modifiers == .command else { return false }
        switch event.charactersIgnoringModifiers {
        case "+", "=": activePane.zoomIn(nil)
        case "-", "_": activePane.zoomOut(nil)
        case "0": activePane.actualSize(nil)
        default: return false
        }
        return true
    }

    private func clicked(_ event: NSEvent) {
        guard event.window === view.window,
              let hit = view.window?.contentView?.hitTest(event.locationInWindow),
              let index = panes.firstIndex(where: { hit.isDescendant(of: $0.view) }),
              index != state.active else { return }
        activate(index)
    }

    func setLayout(_ layout: PaneLayout) {
        let folder = activePane.currentFolder
        let kept = state.setLayout(layout)
        let old = panes
        panes = kept.map { old[$0] }
        for pane in old where !panes.contains(where: { $0 === pane }) { remove(pane) }
        while panes.count < state.count { panes.append(makePane(folder)) }
        arrange()
        activate(state.active)
    }

    func close(_ pane: PaneViewController) {
        guard let index = panes.firstIndex(where: { $0 === pane }), state.close(index) else {
            view.window?.performClose(nil)
            return
        }
        panes.remove(at: index)
        remove(pane)
        arrange()
        activate(state.active)
    }

    private func remove(_ pane: PaneViewController) {
        pane.view.removeFromSuperview()
        pane.removeFromParent()
    }

    /// Rebuilds the split views for the current layout.
    private func arrange() {
        panes.forEach { $0.view.removeFromSuperview() }
        view.subviews.forEach { $0.removeFromSuperview() }

        let views = panes.map(\.view)
        splits = []
        func split(_ children: [NSView], sideBySide: Bool) -> NSView {
            if children.count == 1 { return children[0] }
            let split = GapSplitView()
            split.isVertical = sideBySide
            children.forEach(split.addArrangedSubview)
            self.splits.append(split)
            return split
        }
        let root: NSView
        switch state.layout {
        case .single: root = views[0]
        case .sideBySide: root = split(views, sideBySide: true)
        case .stacked: root = split(views, sideBySide: false)
        case .grid:
            root = split([split(Array(views.prefix(2)), sideBySide: true),
                          split(Array(views.dropFirst(2)), sideBySide: true)], sideBySide: false)
        }
        root.translatesAutoresizingMaskIntoConstraints = false
        let backdrop = GlassBackground()
        backdrop.frame = view.bounds
        view.addSubview(backdrop)
        view.addSubview(root)
        NSLayoutConstraint.activate([
            root.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            root.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -8),
            root.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            root.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),
        ])
        // The inner splits of a grid were created first; list the outer one first.
        splits.reverse()
        placeDividers([])
        layoutControl.selectedSegment = Self.layouts.firstIndex { $0.0 == state.layout } ?? 0
    }

    // MARK: Commands

    @objc func chooseLayout(_ sender: NSMenuItem) { setLayout(Self.layouts[sender.tag].0) }
    @objc private func layoutClicked(_ sender: NSSegmentedControl) {
        setLayout(Self.layouts[sender.selectedSegment].0)
    }

    @objc func focusPane(_ sender: NSMenuItem) { activate(sender.tag) }

    @objc func focusNextPane(_ sender: Any?) {
        state.cycle(by: 1)
        activate(state.active)
    }

    @objc func focusPreviousPane(_ sender: Any?) {
        state.cycle(by: -1)
        activate(state.active)
    }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        switch item.action {
        case #selector(chooseLayout(_:)):
            item.state = Self.layouts[item.tag].0 == state.layout ? .on : .off
        case #selector(focusPane(_:)):
            item.state = item.tag == state.active ? .on : .off
            return item.tag < panes.count
        default: break
        }
        return true
    }

    static func layoutMenuItems() -> [NSMenuItem] {
        layouts.enumerated().map { number, entry in
            let key = entry.0 == .sideBySide ? "D" : ""
            let item = NSMenuItem(title: entry.1, action: #selector(chooseLayout(_:)), keyEquivalent: key)
            item.tag = number
            return item
        }
    }

    // MARK: Toolbar

    private static let layoutItem = NSToolbarItem.Identifier("layout")

    func makeToolbar() -> NSToolbar {
        layoutControl.segmentCount = Self.layouts.count
        layoutControl.trackingMode = .selectOne
        for (number, entry) in Self.layouts.enumerated() {
            layoutControl.setImage(NSImage(systemSymbolName: entry.2, accessibilityDescription: entry.1), forSegment: number)
            layoutControl.setToolTip(entry.1, forSegment: number)
        }
        layoutControl.selectedSegment = Self.layouts.firstIndex { $0.0 == state.layout } ?? 0
        layoutControl.target = self
        layoutControl.action = #selector(layoutClicked(_:))
        let toolbar = NSToolbar(identifier: "main")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        return toolbar
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.toggleSidebar, .flexibleSpace, Self.layoutItem]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarDefaultItemIdentifiers(toolbar)
    }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier identifier: NSToolbarItem.Identifier,
                 willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        guard identifier == Self.layoutItem else { return NSToolbarItem(itemIdentifier: identifier) }
        let item = NSToolbarItem(itemIdentifier: identifier)
        item.label = "Layout"
        item.view = layoutControl
        return item
    }
}
