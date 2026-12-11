import AppKit
import ExplorerCore

/// Toolbar, address bar, file list and status line for one location.
final class PaneViewController: NSViewController, NSMenuItemValidation {
    private var history: NavigationHistory
    private var showHidden = false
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
        history = NavigationHistory(folder)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func loadView() {
        view = NSView(frame: NSRect(x: 0, y: 0, width: 960, height: 620))
        addChild(list)

        let toolbar = NSStackView(views: [backButton, forwardButton, upButton, addressBar])
        toolbar.spacing = 4
        toolbar.edgeInsets = NSEdgeInsets(top: 6, left: 8, bottom: 6, right: 8)
        status.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        status.textColor = .secondaryLabelColor

        for subview in [toolbar, list.view, errorView, status] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(subview)
        }
        NSLayoutConstraint.activate([
            toolbar.topAnchor.constraint(equalTo: view.topAnchor),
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

        list.onOpen = { [weak self] in self?.open($0) }
        list.onBack = { [weak self] in self?.goBack(nil) }
        list.onRefresh = { [weak self] in self?.refresh(nil) }
        list.onSelectionChange = { [weak self] in self?.updateStatus() }
        list.onRename = { [weak self] in self?.rename($0, to: $1) }
        list.contextMenu = { [weak self] in self.map { ContextMenu.items(hasSelection: $0.list.selectionCount > 0) } ?? [] }
        addressBar.onNavigate = { [weak self] in self?.navigate(to: $0) }
        addressBar.onSubmit = { [weak self] in self?.submitAddress($0) }
        addressBar.onEndEditing = { [weak self] in self?.focusList() }

        showCurrentFolder()
    }

    func focusList() { list.focus() }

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

    private func updateWindowTitle() {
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
        if history.goBack() { showCurrentFolder(selecting: leaving) }
    }

    @objc func goForward(_ sender: Any?) {
        if history.goForward() { showCurrentFolder() }
    }

    @objc func goUp(_ sender: Any?) {
        let leaving = history.current
        if history.goUp() { showCurrentFolder(selecting: leaving) }
    }

    @objc func refresh(_ sender: Any?) { reload() }

    @objc func editAddress(_ sender: Any?) { addressBar.beginEditing() }

    @objc func toggleHiddenFiles(_ sender: Any?) {
        showHidden.toggle()
        reload()
    }

    @objc func openFullDiskAccessSettings(_ sender: Any?) { FullDiskAccess.openSettings() }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if let valid = validateFileAction(menuItem) { return valid }
        switch menuItem.action {
        case #selector(goBack(_:)): return history.canGoBack
        case #selector(goForward(_:)): return history.canGoForward
        case #selector(goUp(_:)): return history.canGoUp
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

    private func showCurrentFolder(selecting: URL? = nil) {
        let folder = history.current
        addressBar.show(folder)
        updateWindowTitle()
        backButton.isEnabled = history.canGoBack
        forwardButton.isEnabled = history.canGoForward
        upButton.isEnabled = history.canGoUp
        list.clear()
        errorView.isHidden = true
        status.stringValue = "Loading…"
        watcher = FolderWatcher(folder: folder) { [weak self] in self?.reload() }
        reload(selecting: selecting.map { [$0] } ?? [])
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
        status.stringValue = text
    }

    private func navButton(_ symbol: String, _ label: String, _ action: Selector) -> NSButton {
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)!
        let button = NSButton(image: image, target: self, action: action)
        button.bezelStyle = .texturedRounded
        button.toolTip = label
        button.widthAnchor.constraint(equalToConstant: 30).isActive = true
        return button
    }
}
