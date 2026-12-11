import AppKit
import ExplorerCore

/// The details view.
final class FileListViewController: NSViewController, NSTableViewDataSource, NSTableViewDelegate {
    var onOpen: (([FileItem]) -> Void)?
    var onBack: (() -> Void)?
    var onRefresh: (() -> Void)?
    var onSelectionChange: (() -> Void)?

    private(set) var sort = FileSort()
    private var items: [FileItem] = []
    private let table = FileTableView()
    private let icons = NSCache<NSString, NSImage>()

    var itemCount: Int { items.count }
    var selectionCount: Int { table.numberOfSelectedRows }

    override func loadView() {
        let columns: [(SortKey, String, CGFloat, CGFloat)] = [
            (.name, "Name", 380, 160), (.modified, "Date modified", 120, 90),
            (.type, "Type", 200, 80), (.size, "Size", 90, 60),
        ]
        for (key, title, width, minWidth) in columns {
            let column = NSTableColumn(identifier: .init(key.rawValue))
            column.title = title
            column.width = width
            column.minWidth = minWidth
            column.sortDescriptorPrototype = NSSortDescriptor(key: key.rawValue, ascending: true)
            if key == .size { column.headerCell.alignment = .right }
            table.addTableColumn(column)
        }
        table.dataSource = self
        table.delegate = self
        table.rowHeight = 22
        table.style = .fullWidth
        table.allowsMultipleSelection = true
        table.usesAlternatingRowBackgroundColors = true
        table.columnAutoresizingStyle = .firstColumnOnlyAutoresizingStyle
        table.sortDescriptors = [NSSortDescriptor(key: SortKey.name.rawValue, ascending: true)]
        table.target = self
        table.doubleAction = #selector(doubleClicked)
        table.onKey = { [weak self] in self?.handle($0) ?? false }

        let scroll = NSScrollView()
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = true
        view = scroll
    }

    func focus() { view.window?.makeFirstResponder(table) }

    func clear() {
        items = []
        table.reloadData()
    }

    /// Replaces the listing, keeping the selection by file name across refreshes.
    func show(_ newItems: [FileItem], sortedBy usedSort: FileSort, selecting: URL?) {
        var selected = Set(selectedItems.map(\.name))
        if let selecting { selected = [selecting.lastPathComponent] }
        // The sort may have changed while the folder was loading.
        items = usedSort == sort ? newItems : sort.sorted(newItems)
        table.reloadData()
        select(names: selected)
        if selecting != nil, table.selectedRow >= 0 { table.scrollRowToVisible(table.selectedRow) }
    }

    private var selectedItems: [FileItem] {
        table.selectedRowIndexes.compactMap { $0 < items.count ? items[$0] : nil }
    }

    private func select(names: Set<String>) {
        let rows = IndexSet(items.indices.filter { names.contains(items[$0].name) })
        table.selectRowIndexes(rows, byExtendingSelection: false)
    }

    @objc private func doubleClicked() {
        let row = table.clickedRow
        if row >= 0, row < items.count { onOpen?([items[row]]) }
    }

    private func handle(_ event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
        guard modifiers.isEmpty else { return false }
        switch event.keyCode {
        case 36, 76: // Return, keypad Enter
            if !selectedItems.isEmpty { onOpen?(selectedItems) }
        case 51: // Backspace
            onBack?()
        case 96: // F5
            onRefresh?()
        default:
            return false
        }
        return true
    }

    // MARK: Table

    func numberOfRows(in tableView: NSTableView) -> Int { items.count }

    func tableView(_ tableView: NSTableView, sortDescriptorsDidChange old: [NSSortDescriptor]) {
        guard let descriptor = tableView.sortDescriptors.first,
              let key = descriptor.key.flatMap(SortKey.init(rawValue:)) else { return }
        let selected = Set(selectedItems.map(\.name))
        sort = FileSort(key: key, ascending: descriptor.ascending)
        items = sort.sorted(items)
        table.reloadData()
        select(names: selected)
    }

    func tableViewSelectionDidChange(_ notification: Notification) { onSelectionChange?() }

    func tableView(_ tableView: NSTableView, typeSelectStringFor column: NSTableColumn?, row: Int) -> String? {
        column?.identifier.rawValue == SortKey.name.rawValue ? items[row].name : nil
    }

    func tableView(_ tableView: NSTableView, viewFor column: NSTableColumn?, row: Int) -> NSView? {
        guard let column, let key = SortKey(rawValue: column.identifier.rawValue) else { return nil }
        let cell = table.makeView(withIdentifier: column.identifier, owner: nil) as? FileCell
            ?? FileCell(identifier: column.identifier, hasIcon: key == .name)
        let item = items[row]
        let text: String
        switch key {
        case .name: text = item.name
        case .modified: text = Formatting.date(item.modified)
        case .type: text = item.type
        case .size: text = Formatting.size(item.size)
        }
        cell.label.stringValue = text
        cell.label.alignment = key == .size ? .right : .natural
        cell.label.textColor = key == .name ? .labelColor : .secondaryLabelColor
        cell.imageView?.image = key == .name ? icon(for: item) : nil
        cell.alphaValue = item.isHidden ? 0.55 : 1
        return cell
    }

    /// Icons are shared by extension; apps and other packages have their own.
    private func icon(for item: FileItem) -> NSImage {
        let ext = item.url.pathExtension.lowercased()
        let unique = ext == "app" || (item.isFolder && !ext.isEmpty)
        let key = (unique ? item.url.path : item.isFolder ? "/folder" : "." + ext) as NSString
        if let cached = icons.object(forKey: key) { return cached }
        let icon = NSWorkspace.shared.icon(forFile: item.url.path)
        icons.setObject(icon, forKey: key)
        return icon
    }
}
