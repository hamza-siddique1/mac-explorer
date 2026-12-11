import AppKit

/// Favourite folders and drives. Clicking one opens it in the active pane.
final class SidebarViewController: NSViewController, NSTableViewDataSource, NSTableViewDelegate, NSMenuDelegate {
    var onOpen: ((URL) -> Void)?
    var onOpenInNewTab: ((URL) -> Void)?

    private enum Row {
        case header(String)
        case favorite(URL)
        case drive(URL, name: String, canEject: Bool)

        var url: URL? {
            switch self {
            case .header: return nil
            case .favorite(let url), .drive(let url, _, _): return url
            }
        }
    }

    private var rows: [Row] = []
    private let table = NSTableView()

    override func loadView() {
        let column = NSTableColumn(identifier: .init("item"))
        column.resizingMask = .autoresizingMask
        table.addTableColumn(column)
        table.headerView = nil
        table.style = .sourceList
        table.rowHeight = 24
        table.dataSource = self
        table.delegate = self
        table.target = self
        table.action = #selector(clicked)
        // Keyboard focus stays in the pane, so shortcuts keep working after a click here.
        table.refusesFirstResponder = true
        let menu = NSMenu()
        menu.delegate = self
        table.menu = menu

        let scroll = NSScrollView()
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        view = scroll

        NotificationCenter.default.addObserver(self, selector: #selector(reload),
                                               name: FavoritesModel.changed, object: nil)
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification,
                     NSWorkspace.didRenameVolumeNotification] {
            workspace.addObserver(self, selector: #selector(reload), name: name, object: nil)
        }
        reload()
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        // The one column fills the sidebar, so that names are not cut short.
        table.sizeLastColumnToFit()
    }

    @objc private func reload() {
        let keys: [URLResourceKey] = [.volumeLocalizedNameKey, .volumeIsEjectableKey, .volumeIsRemovableKey,
                                      .volumeIsLocalKey]
        let volumes = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys,
                                                            options: .skipHiddenVolumes) ?? []
        let drives = volumes.map { url -> Row in
            let values = try? url.resourceValues(forKeys: Set(keys))
            let canEject = url.path != "/" && (values?.volumeIsEjectable == true
                || values?.volumeIsRemovable == true || values?.volumeIsLocal == false)
            return .drive(url, name: values?.volumeLocalizedName ?? url.lastPathComponent, canEject: canEject)
        }
        rows = [.header("Favourites")] + FavoritesModel.shared.favorites.urls.map(Row.favorite)
            + [.header("Drives")] + drives
        table.reloadData()
    }

    @objc private func clicked() {
        guard rows.indices.contains(table.clickedRow), let url = rows[table.clickedRow].url else { return }
        onOpen?(url)
        table.deselectAll(nil)
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        guard rows.indices.contains(table.clickedRow), let url = rows[table.clickedRow].url else { return }
        add("Open in New Tab", #selector(openInNewTab(_:)), url, to: menu)
        switch rows[table.clickedRow] {
        case .favorite: add("Remove from Favourites", #selector(removeFavorite(_:)), url, to: menu)
        case .drive(_, _, true): add("Eject", #selector(eject(_:)), url, to: menu)
        default: break
        }
    }

    private func add(_ title: String, _ action: Selector, _ url: URL, to menu: NSMenu) {
        let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
        item.target = self
        item.representedObject = url
    }

    @objc private func openInNewTab(_ item: NSMenuItem) {
        if let url = item.representedObject as? URL { onOpenInNewTab?(url) }
    }

    @objc private func removeFavorite(_ item: NSMenuItem) {
        if let url = item.representedObject as? URL { FavoritesModel.shared.remove(url) }
    }

    @objc private func eject(_ item: NSMenuItem) {
        guard let url = item.representedObject as? URL else { return }
        // Ejecting can take a while.
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                try NSWorkspace.shared.unmountAndEjectDevice(at: url)
            } catch {
                DispatchQueue.main.async {
                    Alerts.show("“\(url.lastPathComponent)” could not be ejected.",
                                error.localizedDescription, in: self.view.window)
                }
            }
        }
    }

    // MARK: Table

    func numberOfRows(in tableView: NSTableView) -> Int { rows.count }

    func tableView(_ tableView: NSTableView, isGroupRow row: Int) -> Bool {
        if case .header = rows[row] { return true }
        return false
    }

    func tableView(_ tableView: NSTableView, shouldSelectRow row: Int) -> Bool { rows[row].url != nil }

    func tableView(_ tableView: NSTableView, viewFor column: NSTableColumn?, row: Int) -> NSView? {
        let cell = NSTableCellView()
        let label = NSTextField(labelWithString: "")
        label.lineBreakMode = .byTruncatingMiddle
        label.translatesAutoresizingMaskIntoConstraints = false
        cell.addSubview(label)
        cell.textField = label
        label.trailingAnchor.constraint(equalTo: cell.trailingAnchor).isActive = true
        label.centerYAnchor.constraint(equalTo: cell.centerYAnchor).isActive = true

        let symbol: String
        switch rows[row] {
        case .header(let title):
            label.stringValue = title
            label.leadingAnchor.constraint(equalTo: cell.leadingAnchor).isActive = true
            return cell
        case .favorite(let url):
            label.stringValue = url.lastPathComponent
            cell.toolTip = url.path
            symbol = ["Desktop": "menubar.dock.rectangle", "Documents": "doc", "Downloads": "arrow.down.circle",
                      "Applications": "square.grid.2x2"][url.lastPathComponent]
                ?? (url.path == NSHomeDirectory() ? "house" : "folder")
        case .drive(let url, let name, let canEject):
            label.stringValue = name
            cell.toolTip = url.path
            symbol = canEject ? "externaldrive" : "internaldrive"
        }
        let icon = NSImageView(image: NSImage(systemSymbolName: symbol, accessibilityDescription: nil) ?? NSImage())
        icon.translatesAutoresizingMaskIntoConstraints = false
        cell.addSubview(icon)
        cell.imageView = icon
        NSLayoutConstraint.activate([
            icon.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 2),
            icon.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 18),
            label.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 6),
        ])
        return cell
    }
}
