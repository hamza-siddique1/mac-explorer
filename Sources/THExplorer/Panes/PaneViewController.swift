import AppKit
import ExplorerCore

/// Tabs, toolbar, address bar, file list and status line.
final class PaneViewController: NSViewController, NSMenuItemValidation {
    weak var workspace: WorkspaceViewController?
    /// Draws the border that marks the active pane.
    private let highlight = HighlightView()
    var tabs: TabList
    /// The active tab's history.
    private var history: NavigationHistory {
        get { tabs.active.history }
        set { tabs.active.history = newValue }
    }
    let tabBar = TabBar()
    var showHidden = false
    private var watcher: FolderWatcher?
    /// Bumped on each load so that a slow, outdated load is ignored.
    private var loadGeneration = 0
    private let loadQueue = DispatchQueue(label: "pane.load", qos: .userInitiated, attributes: .concurrent)

    let list = FileListViewController()
    private let addressBar = AddressBar()
    private let status = NSTextField(labelWithString: "")
    private lazy var backButton = navButton("chevron.left", "Back", #selector(goBack(_:)))
    private lazy var forwardButton = navButton("chevron.right", "Forward", #selector(goForward(_:)))
    private lazy var upButton = navButton("arrow.up", "Up", #selector(goUp(_:)))
    private let errorView = ErrorView()

    init(folder: URL) {
        tabs = TabList(TabState(folder: folder))
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func loadView() {
        view = NSView(frame: NSRect(x: 0, y: 0, width: 960, height: 620))
        addChild(list)
        view.wantsLayer = true
        view.layer?.cornerRadius = GlassCard.radius
        view.layer?.cornerCurve = .continuous
        view.layer?.masksToBounds = true
        let card = GlassCard()
        card.frame = view.bounds
        view.addSubview(card)

        let toolbar = NSStackView(views: [backButton, forwardButton, upButton, addressBar, viewButton()])
        toolbar.spacing = 4
        toolbar.edgeInsets = NSEdgeInsets(top: 6, left: 8, bottom: 6, right: 8)
        status.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        status.textColor = .secondaryLabelColor

        for subview in [tabBar, toolbar, list.view, errorView, status] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(subview)
        }
        highlight.frame = view.bounds
        highlight.autoresizingMask = [.width, .height]
        highlight.isHidden = true
        view.addSubview(highlight)
        NSLayoutConstraint.activate([
            view.widthAnchor.constraint(greaterThanOrEqualToConstant: 260),
            view.heightAnchor.constraint(greaterThanOrEqualToConstant: 160),
            tabBar.topAnchor.constraint(equalTo: view.topAnchor),
            tabBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tabBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            toolbar.topAnchor.constraint(equalTo: tabBar.bottomAnchor),
            toolbar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            toolbar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            addressBar.heightAnchor.constraint(equalToConstant: 26),
            list.view.topAnchor.constraint(equalTo: toolbar.bottomAnchor),
            list.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            list.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            list.view.bottomAnchor.constraint(equalTo: status.topAnchor, constant: -4),
            status.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            status.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -8),
            status.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -4),
            errorView.topAnchor.constraint(equalTo: list.view.topAnchor),
            errorView.bottomAnchor.constraint(equalTo: list.view.bottomAnchor),
            errorView.leadingAnchor.constraint(equalTo: list.view.leadingAnchor),
            errorView.trailingAnchor.constraint(equalTo: list.view.trailingAnchor),
        ])

        tabBar.onSelect = { [weak self] in self?.selectTab($0) }
        tabBar.onClose = { [weak self] in self?.closeTab(at: $0) }
        tabBar.onNew = { [weak self] in self?.newTab(nil) }
        list.onDrop = { [weak self] in self?.transfer($0, to: $1, mode: $2) }
        list.currentFolder = { [weak self] in self?.currentFolder }
        list.onOpen = { [weak self] in self?.open($0) }
        list.folderMenu = { [weak self] folder in
            self.map { ContextMenu.items(inside: folder, target: $0) } ?? []
        }
        list.showsHidden = { [weak self] in self?.showHidden ?? false }
        list.onShow = { [weak self] folder, item in
            guard let self else { return }
            if item.isFolder {
                if item.url.path != self.currentFolder.path { self.navigate(to: item.url) }
            } else {
                if folder.path != self.currentFolder.path { self.history.visit(folder) }
                self.showCurrentFolder(selecting: [item.url])
            }
            self.focusList()
        }
        list.onBack = { [weak self] in self?.goBack(nil) }
        list.onRefresh = { [weak self] in self?.refresh(nil) }
        list.onSelectionChange = { [weak self] in self?.updateStatus() }
        list.onRename = { [weak self] in self?.rename($0, to: $1) }
        list.contextMenu = { [weak self] in self.map { ContextMenu.items(for: $0.list.selectedItems) } ?? [] }
        addressBar.onNavigate = { [weak self] in self?.navigate(to: $0) }
        addressBar.onSubmit = { [weak self] in self?.submitAddress($0) }
        addressBar.onEndEditing = { [weak self] in self?.focusList() }

        list.apply(tabs.active.sort)
        list.apply(zoom: tabs.active.zoom)
        list.apply(viewMode: tabs.active.viewMode)
        showCurrentFolder()
    }

    func snapshot() -> SessionState.Pane {
        var current = tabs
        if isViewLoaded { current.active.sort = list.sort }
        return SessionState.Pane(tabs: current, showHidden: showHidden)
    }

    func focusList() { list.focus() }

    func setHighlighted(_ on: Bool) { highlight.isHidden = !on }

    var currentFolder: URL { history.current }

    /// While typing in a field, Undo belongs to the text, not to files.
    override func responds(to selector: Selector!) -> Bool {
        if selector == #selector(undo(_:)), isViewLoaded, isEditingText { return false }
        return super.responds(to: selector)
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        updateWindowTitle()
    }

    /// The window is named after the active pane's folder.
    func updateWindowTitle() {
        guard workspace?.activePane === self else { return }
        let folder = history.current
        view.window?.title = folder.path == "/" ? "Macintosh HD" : folder.lastPathComponent
    }

    // MARK: Navigation

    func navigate(to folder: URL) {
        history.visit(folder)
        showCurrentFolder()
    }

    @objc func goBack(_ sender: Any?) {
        let leaving = history.current
        if history.goBack() { showCurrentFolder(selecting: [leaving]) }
    }

    @objc func goForward(_ sender: Any?) {
        if history.goForward() { showCurrentFolder() }
    }

    @objc func goUp(_ sender: Any?) {
        // While typing, Cmd+Up moves the cursor instead.
        if sender is NSMenuItem, let editor = view.window?.firstResponder as? NSText {
            editor.moveToBeginningOfDocument(nil)
            return
        }
        let leaving = history.current
        if history.goUp() { showCurrentFolder(selecting: [leaving]) }
    }

    @objc func refresh(_ sender: Any?) { reload() }

    @objc func editAddress(_ sender: Any?) { addressBar.beginEditing() }

    @objc func toggleHiddenFiles(_ sender: Any?) {
        showHidden.toggle()
        reload()
    }

    @objc func chooseViewMode(_ sender: NSMenuItem) {
        let mode = ViewMode.allCases[sender.tag]
        tabs.active.viewMode = mode
        list.apply(viewMode: mode)
        updateStatus()
    }

    @objc func chooseSort(_ sender: NSMenuItem) {
        guard let key = (sender.representedObject as? String).flatMap(SortKey.init(rawValue:)) else { return }
        // Choosing the current order again reverses it.
        let ascending = list.sort.key == key ? !list.sort.ascending : key != .modified
        list.sortBy(FileSort(key: key, ascending: ascending))
    }

    /// The button beside the address bar.
    private func viewButton() -> NSPopUpButton {
        let button = NSPopUpButton(frame: .zero, pullsDown: true)
        button.isBordered = false
        button.toolTip = "Change view"
        button.refusesFirstResponder = true
        // A pull-down shows its first item as the button itself.
        let face = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        face.image = NSImage(systemSymbolName: "square.grid.2x2", accessibilityDescription: "View")
        button.menu?.addItem(face)
        for item in ContextMenu.viewModeItems() {
            item.target = self
            button.menu?.addItem(item)
        }
        button.menu?.addItem(.separator())
        let sortMenu = ContextMenu.sortMenu()
        sortMenu.submenu?.items.forEach { $0.target = self }
        button.menu?.addItem(sortMenu)
        button.widthAnchor.constraint(equalToConstant: 44).isActive = true
        return button
    }

    @objc func zoomIn(_ sender: Any?) { setZoom(Zoom.step(tabs.active.zoom, by: 1)) }
    @objc func zoomOut(_ sender: Any?) { setZoom(Zoom.step(tabs.active.zoom, by: -1)) }
    @objc func actualSize(_ sender: Any?) { setZoom(1) }

    /// Zoom belongs to the tab, not the pane.
    private func setZoom(_ zoom: Double) {
        tabs.active.zoom = zoom
        list.apply(zoom: zoom)
        updateStatus()
    }

    @objc func openFullDiskAccessSettings(_ sender: Any?) { FullDiskAccess.openSettings() }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if let valid = validateFileAction(menuItem) { return valid }
        switch menuItem.action {
        case #selector(chooseViewMode(_:)):
            menuItem.state = ViewMode.allCases[menuItem.tag] == tabs.active.viewMode ? .on : .off
        case #selector(chooseSort(_:)):
            menuItem.state = menuItem.representedObject as? String == list.sort.key.rawValue ? .on : .off
        case #selector(goBack(_:)): return history.canGoBack
        case #selector(goForward(_:)): return history.canGoForward
        case #selector(goUp(_:)): return history.canGoUp || isEditingText
        case #selector(toggleHiddenFiles(_:)): menuItem.state = showHidden ? .on : .off
        default: break
        }
        return true
    }

    func open(_ items: [FileItem]) {
        if items.count == 1, items[0].isFolder {
            navigate(to: items[0].url)
            return
        }
        for item in items where !item.isFolder {
            if !NSWorkspace.shared.open(item.url) {
                Alerts.show("“\(item.name)” could not be opened.", "No application is able to open it.", in: view.window)
            }
        }
    }

    private func submitAddress(_ text: String) {
        switch PathInput.resolve(text, relativeTo: history.current) {
        case .folder(let url): navigate(to: url)
        case .file(let url): NSWorkspace.shared.open(url)
        case .notFound: Alerts.show("Path not found", "There is no file or folder at “\(text)”.", in: view.window)
        }
    }

    // MARK: Loading

    func showCurrentFolder(selecting: [URL] = []) {
        let folder = history.current
        addressBar.show(folder)
        updateTabBar()
        updateWindowTitle()
        backButton.isEnabled = history.canGoBack
        forwardButton.isEnabled = history.canGoForward
        upButton.isEnabled = history.canGoUp
        list.clear()
        errorView.isHidden = true
        status.stringValue = "Loading…"
        watcher = FolderWatcher(folder: folder) { [weak self] in self?.reload() }
        reload(selecting: selecting)
    }

    /// Reads the folder again. `selecting` replaces the selection once loaded.
    func reload(selecting: [URL] = [], thenRename: Bool = false) {
        loadGeneration += 1
        let generation = loadGeneration
        let folder = history.current
        let includeHidden = showHidden
        let sort = list.sort
        loadQueue.async { [weak self] in
            let result = Result { sort.sorted(try DirectoryLoader.load(folder, includeHidden: includeHidden)) }
            DispatchQueue.main.async {
                guard let self, generation == self.loadGeneration else { return }
                switch result {
                case .success(let items):
                    self.errorView.isHidden = true
                    self.list.show(items, sortedBy: sort, selecting: selecting)
                    if thenRename { self.list.beginRename() }
                    self.updateStatus()
                case .failure(let error):
                    self.list.clear()
                    self.errorView.show(error)
                    self.status.stringValue = ""
                }
            }
        }
    }

    private func updateStatus() {
        let total = list.itemCount
        let selected = list.selectionCount
        var text = total == 1 ? "1 item" : "\(total) items"
        if selected > 0 { text += "   \(selected) selected" }
        if tabs.active.zoom != 1 { text += "   Zoom \(Int((tabs.active.zoom * 100).rounded()))%" }
        status.stringValue = text
    }

    private func navButton(_ symbol: String, _ label: String, _ action: Selector) -> NSButton {
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)!
        let button = NSButton(image: image, target: self, action: action)
        button.bezelStyle = .texturedRounded
        button.isBordered = false
        button.toolTip = label
        button.widthAnchor.constraint(equalToConstant: 30).isActive = true
        return button
    }
}

/// A coloured frame that lets clicks through.
private final class HighlightView: NSView {
    override func draw(_ dirtyRect: NSRect) {
        NSColor.controlAccentColor.withAlphaComponent(0.85).setStroke()
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1),
                                xRadius: GlassCard.radius - 1, yRadius: GlassCard.radius - 1)
        path.lineWidth = 2
        path.stroke()
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
