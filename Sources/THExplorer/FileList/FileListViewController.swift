import AppKit
import ExplorerCore

/// The details view.
final class FileListViewController: NSViewController, NSTableViewDataSource, NSTableViewDelegate,
                                    NSTextFieldDelegate, NSMenuDelegate,
                                    NSCollectionViewDataSource, NSCollectionViewDelegate {
    var onOpen: (([FileItem]) -> Void)?
    var onBack: (() -> Void)?
    var onRefresh: (() -> Void)?
    var onSelectionChange: (() -> Void)?
    var onRename: ((URL, String) -> Void)?
    var contextMenu: (() -> [NSMenuItem])?
    var onDrop: (([URL], URL, TransferMode) -> Void)?
    var currentFolder: (() -> URL?)?

    private var renaming: (item: FileItem, field: NSTextField)?
    /// A refresh that arrived during a rename; applied afterwards so the editor is not destroyed.
    private var deferredListing: (() -> Void)?

    private(set) var sort = FileSort()
    private(set) var zoom = 1.0
    private var items: [FileItem] = []
    private let table = FileTableView()
    private(set) var viewMode = ViewMode.details
    private let grid = FileGridView()
    private let gridLayout = NSCollectionViewFlowLayout()
    private let tableScroll = NSScrollView()
    private let gridScroll = NSScrollView()
    private let icons = NSCache<NSString, NSImage>()

    var itemCount: Int { items.count }
    var selectionCount: Int { selectedRows.count }
    private var usesTable: Bool { viewMode == .details || isColumns }
    private var isColumns: Bool { viewMode == .columns }
    private let parentColumn = SideColumn()
    private let previewColumn = SideColumn()
    private var header: NSTableHeaderView?
    private var nameWidth: CGFloat = 380
    /// An item was clicked in a neighbouring column.
    var onShow: ((_ folder: URL, _ item: FileItem) -> Void)?
    var showsHidden: (() -> Bool)?
    var folderMenu: ((URL) -> [NSMenuItem])?

    private var selectedRows: IndexSet {
        usesTable ? table.selectedRowIndexes : IndexSet(grid.selectionIndexPaths.map(\.item))
    }

    private func selectRows(_ rows: IndexSet) {
        if usesTable {
            table.selectRowIndexes(rows, byExtendingSelection: false)
        } else {
            grid.selectionIndexPaths = Set(rows.map { IndexPath(item: $0, section: 0) })
            onSelectionChange?()
        }
    }

    private func reloadItems() {
        if usesTable {
            table.reloadData()
        } else {
            table.reloadData() // Emptied while hidden, see numberOfRows.
            grid.reloadData()
        }
    }

    /// Switches between details, list and icons, keeping the selection.
    func apply(viewMode newMode: ViewMode) {
        guard newMode != viewMode else { return }
        cancelRename()
        let selected = Set(selectedItems.map(\.name))
        let hadFocus = view.window?.firstResponder === table || view.window?.firstResponder === grid
        let wasColumns = isColumns
        viewMode = newMode
        if wasColumns != isColumns { configureColumns() }
        tableScroll.isHidden = !usesTable
        gridScroll.isHidden = usesTable
        updateGridLayout()
        reloadItems()
        if !usesTable { grid.layoutSubtreeIfNeeded() }
        select(names: selected)
        updateSideColumns()
        if hadFocus { focus() }
    }

    /// The Columns view is the same table showing only names, between two side columns.
    private func configureColumns() {
        let name = table.tableColumns[0]
        if isColumns {
            nameWidth = name.width
            header = table.headerView
        }
        table.tableColumns.dropFirst().forEach { $0.isHidden = isColumns }
        table.headerView = isColumns ? nil : header
        tableScroll.hasHorizontalScroller = !isColumns
        if !isColumns { name.width = nameWidth }
        layoutColumns()
    }

    private func layoutColumns() {
        let bounds = view.bounds
        parentColumn.isHidden = !isColumns
        previewColumn.isHidden = !isColumns
        gridScroll.frame = bounds
        guard isColumns else {
            tableScroll.frame = bounds
            return
        }
        let width = (bounds.width / 3).rounded(.down)
        parentColumn.frame = NSRect(x: 0, y: 0, width: width - 1, height: bounds.height)
        tableScroll.frame = NSRect(x: width, y: 0, width: width - 1, height: bounds.height)
        previewColumn.frame = NSRect(x: width * 2, y: 0, width: bounds.width - width * 2, height: bounds.height)
        table.sizeLastColumnToFit()
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        layoutColumns()
    }

    private func updateSideColumns() {
        updateParentColumn()
        updatePreviewColumn()
    }

    private func updateParentColumn() {
        guard isColumns else { return }
        let current = currentFolder?()
        let parent = current.flatMap { $0.path == "/" ? nil : $0.deletingLastPathComponent() }
        parentColumn.show(parent, selected: current, includeHidden: showsHidden?() ?? false, sort: sort, zoom: zoom)
    }

    private func updatePreviewColumn() {
        guard isColumns else { return }
        let selected = selectedItems
        let folder = selected.count == 1 && selected[0].isFolder ? selected[0].url : nil
        previewColumn.show(folder, selected: nil, includeHidden: showsHidden?() ?? false, sort: sort, zoom: zoom)
    }

    private func heading(_ row: Int) -> String? {
        isColumns && sort.key == .size && row < items.count ? SizeGroup.heading(at: row, in: items) : nil
    }

    func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
        tableView.rowHeight + (heading(row) == nil ? 0 : GroupRowView.headingHeight)
    }

    func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
        isColumns ? GroupRowView(heading: heading(row)) : nil
    }

    private func updateGridLayout() {
        gridLayout.itemSize = FileGridItem.size(for: viewMode, zoom: zoom)
        // The list fills each column from top to bottom, as in Explorer.
        gridLayout.scrollDirection = viewMode == .list ? .horizontal : .vertical
        gridScroll.hasHorizontalScroller = viewMode == .list
        gridScroll.hasVerticalScroller = viewMode != .list
        gridLayout.invalidateLayout()
    }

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
        table.style = .inset
        table.backgroundColor = .clear
        table.allowsMultipleSelection = true
        table.usesAlternatingRowBackgroundColors = false
        table.columnAutoresizingStyle = .firstColumnOnlyAutoresizingStyle
        table.sortDescriptors = [NSSortDescriptor(key: SortKey.name.rawValue, ascending: true)]
        table.target = self
        table.doubleAction = #selector(doubleClicked)
        table.onKey = { [weak self] in self?.handle($0) ?? false }
        table.registerForDraggedTypes([.fileURL])
        table.setDraggingSourceOperationMask([.copy, .move], forLocal: true)
        table.setDraggingSourceOperationMask([.copy, .move], forLocal: false)
        let menu = NSMenu()
        menu.delegate = self
        table.menu = menu
        NotificationCenter.default.addObserver(self, selector: #selector(refreshCutMarks),
                                               name: FileClipboard.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(refreshCutMarks),
                                               name: NSApplication.didBecomeActiveNotification, object: nil)

        NotificationCenter.default.addObserver(self, selector: #selector(refreshColors),
                                               name: FolderColorsModel.changed, object: nil)

        tableScroll.documentView = table
        tableScroll.hasVerticalScroller = true
        tableScroll.hasHorizontalScroller = true

        gridLayout.minimumInteritemSpacing = 4
        gridLayout.minimumLineSpacing = 4
        gridLayout.sectionInset = NSEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        grid.collectionViewLayout = gridLayout
        grid.register(FileGridItem.self, forItemWithIdentifier: FileGridItem.identifier)
        grid.isSelectable = true
        grid.allowsMultipleSelection = true
        grid.allowsEmptySelection = true
        grid.backgroundColors = [.clear]
        grid.dataSource = self
        grid.delegate = self
        grid.onKey = { [weak self] in self?.handle($0) ?? false }
        grid.onDoubleClick = { [weak self] in self?.open(row: $0) }
        grid.onContextMenu = { [weak self] index in
            let menu = NSMenu()
            self?.fill(menu, clicked: index ?? -1)
            return menu
        }
        grid.registerForDraggedTypes([.fileURL])
        grid.setDraggingSourceOperationMask([.copy, .move], forLocal: true)
        grid.setDraggingSourceOperationMask([.copy, .move], forLocal: false)
        gridScroll.documentView = grid
        gridScroll.isHidden = true

        view = NSView()
        for scroll in [tableScroll, gridScroll] {
            scroll.drawsBackground = false
            view.addSubview(scroll)
        }
        for column in [parentColumn, previewColumn] {
            column.isHidden = true
            column.icon = { [weak self] in self?.icon(for: $0) ?? NSImage() }
            column.onClick = { [weak self] in self?.onShow?($0, $1) }
            column.menuItems = { [weak self] in self?.folderMenu?($0) ?? [] }
            view.addSubview(column)
        }
    }

    func focus() { view.window?.makeFirstResponder(usesTable ? table : grid) }

    /// Switches to another tab's sort order, including the arrow in the header.
    func apply(_ newSort: FileSort) {
        sort = newSort
        table.sortDescriptors = [NSSortDescriptor(key: newSort.key.rawValue, ascending: newSort.ascending)]
    }

    /// Sorts from a menu, for views without column headers.
    func sortBy(_ newSort: FileSort) {
        table.sortDescriptors = [NSSortDescriptor(key: newSort.key.rawValue, ascending: newSort.ascending)]
    }

    /// Scales rows, text, icons and column widths.
    func apply(zoom newZoom: Double) {
        guard newZoom != zoom else { return }
        cancelRename()
        let ratio = newZoom / zoom
        zoom = newZoom
        table.rowHeight = (22 * zoom).rounded()
        // The name column takes whatever width the others leave.
        var added: CGFloat = 0
        for column in table.tableColumns.dropFirst() {
            let old = column.width
            column.width = old * ratio
            added += column.width - old
        }
        let name = table.tableColumns[0]
        name.width = max(name.minWidth, name.width - added)
        updateGridLayout()
        let selected = Set(selectedItems.map(\.name))
        reloadItems()
        select(names: selected)
        updateSideColumns()
    }

    func clear() {
        deferredListing = nil
        cancelRename()
        items = []
        reloadItems()
        updatePreviewColumn()
    }

    /// Replaces the listing, keeping the selection by file name across refreshes.
    func show(_ newItems: [FileItem], sortedBy usedSort: FileSort, selecting: [URL]) {
        if renaming != nil {
            deferredListing = { [weak self] in self?.show(newItems, sortedBy: usedSort, selecting: selecting) }
            return
        }
        var selected = Set(selectedItems.map(\.name))
        if !selecting.isEmpty { selected = Set(selecting.map(\.lastPathComponent)) }
        // The sort may have changed while the folder was loading.
        items = usedSort == sort ? newItems : sort.sorted(newItems)
        reloadItems()
        select(names: selected)
        updateSideColumns()
        if !selecting.isEmpty, let first = selectedRows.first { scrollTo(first) }
    }

    var selectedItems: [FileItem] {
        selectedRows.compactMap { $0 < items.count ? items[$0] : nil }
    }

    private func select(names: Set<String>) {
        let rows = IndexSet(items.indices.filter { names.contains(items[$0].name) })
        selectRows(rows)
    }

    private func scrollTo(_ row: Int) {
        if usesTable {
            table.scrollRowToVisible(row)
        } else {
            grid.layoutSubtreeIfNeeded()
            grid.scrollToItems(at: [IndexPath(item: row, section: 0)], scrollPosition: .nearestHorizontalEdge.union(.nearestVerticalEdge))
        }
    }

    @objc private func doubleClicked() { open(row: table.clickedRow) }

    private func open(row: Int) {
        if row >= 0, row < items.count { onOpen?([items[row]]) }
    }

    private func handle(_ event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
        let command: Selector?
        switch (event.keyCode, modifiers) {
        case (120, []): command = #selector(PaneViewController.renameSelection(_:)) // F2
        case (117, []), (51, [.command]), (117, [.command]):
            command = #selector(PaneViewController.moveSelectionToTrash(_:))
        case (51, [.command, .shift]), (117, [.command, .shift]):
            command = #selector(PaneViewController.deleteSelectionPermanently(_:))
        default: command = nil
        }
        if let command {
            if !event.isARepeat { NSApp.sendAction(command, to: nil, from: self) }
            return true
        }
        if event.keyCode == 48, modifiers.subtracting(.shift).isEmpty { // Tab
            NSApp.sendAction(modifiers.isEmpty ? #selector(WorkspaceViewController.focusNextPane(_:))
                             : #selector(WorkspaceViewController.focusPreviousPane(_:)), to: nil, from: self)
            return true
        }
        // Arrow keys carry extra flags, but none of the four checked here.
        if isColumns, modifiers.isEmpty, event.keyCode == 124 { // Right: into the folder
            if selectedItems.count == 1, selectedItems[0].isFolder { onOpen?(selectedItems) }
            return true
        }
        if isColumns, modifiers.isEmpty, event.keyCode == 123 { // Left: up
            NSApp.sendAction(#selector(PaneViewController.goUp(_:)), to: nil, from: self)
            return true
        }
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

    // MARK: Rename

    func beginRename() {
        guard renaming == nil, selectedRows.count == 1, let row = selectedRows.first, row < items.count else { return }
        scrollTo(row)
        let label: NSTextField?
        if usesTable {
            let column = table.column(withIdentifier: .init(SortKey.name.rawValue))
            label = (table.view(atColumn: column, row: row, makeIfNecessary: true) as? FileCell)?.label
        } else {
            label = (grid.item(at: IndexPath(item: row, section: 0)) as? FileGridItem)?.label
        }
        guard let field = label else { return }
        let item = items[row]
        renaming = (item, field)
        field.isEditable = true
        field.delegate = self
        view.window?.makeFirstResponder(field)
        // Select the name without its extension.
        let name = item.name as NSString
        let stem = item.isFolder ? name : name.deletingPathExtension as NSString
        field.currentEditor()?.selectedRange = NSRange(location: 0, length: stem.length)
    }

    private func cancelRename() {
        guard let current = renaming else { return }
        current.field.stringValue = current.item.name
        finishRename(commit: false)
        focus()
    }

    private func finishRename(commit: Bool) {
        guard let (item, field) = renaming else { return }
        renaming = nil
        let newName = field.stringValue
        field.isEditable = false
        field.delegate = nil
        field.abortEditing()
        field.stringValue = item.name
        let deferred = deferredListing
        deferredListing = nil
        deferred?()
        if commit && newName != item.name { onRename?(item.url, newName) }
    }

    func controlTextDidEndEditing(_ notification: Notification) {
        let movement = notification.userInfo?["NSTextMovement"] as? Int
        // Wait for AppKit to finish ending the edit before touching the table.
        DispatchQueue.main.async {
            self.finishRename(commit: true)
            if movement == NSTextMovement.return.rawValue { self.focus() }
        }
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard selector == #selector(NSResponder.cancelOperation(_:)) else { return false }
        cancelRename()
        return true
    }

    // MARK: Drag and drop

    func tableView(_ tableView: NSTableView, pasteboardWriterForRow row: Int) -> NSPasteboardWriting? {
        row < items.count ? items[row].url as NSURL : nil
    }

    func tableView(_ tableView: NSTableView, validateDrop info: NSDraggingInfo, proposedRow row: Int,
                   proposedDropOperation operation: NSTableView.DropOperation) -> NSDragOperation {
        // Onto a folder row, or else into the folder being shown.
        let onFolder = operation == .on && row >= 0 && row < items.count && items[row].isFolder
        if !onFolder { tableView.setDropRow(-1, dropOperation: .on) }
        guard let drop = drop(info, row: onFolder ? row : -1) else { return [] }
        return drop.mode == .move ? .move : .copy
    }

    func tableView(_ tableView: NSTableView, acceptDrop info: NSDraggingInfo, row: Int,
                   dropOperation: NSTableView.DropOperation) -> Bool {
        guard let drop = drop(info, row: row) else { return false }
        // Let the drag finish before any question is shown.
        DispatchQueue.main.async { self.onDrop?(drop.sources, drop.folder, drop.mode) }
        return true
    }

    func collectionView(_ collectionView: NSCollectionView,
                        pasteboardWriterForItemAt indexPath: IndexPath) -> NSPasteboardWriting? {
        indexPath.item < items.count ? items[indexPath.item].url as NSURL : nil
    }

    func collectionView(_ collectionView: NSCollectionView, validateDrop info: NSDraggingInfo,
                        proposedIndexPath: AutoreleasingUnsafeMutablePointer<NSIndexPath>,
                        dropOperation: UnsafeMutablePointer<NSCollectionView.DropOperation>) -> NSDragOperation {
        let row = proposedIndexPath.pointee.item
        let onFolder = dropOperation.pointee == .on && row < items.count && items[row].isFolder
        if !onFolder { dropOperation.pointee = .before }
        guard let drop = drop(info, row: onFolder ? row : -1) else { return [] }
        return drop.mode == .move ? .move : .copy
    }

    func collectionView(_ collectionView: NSCollectionView, acceptDrop info: NSDraggingInfo,
                        indexPath: IndexPath, dropOperation: NSCollectionView.DropOperation) -> Bool {
        guard let drop = drop(info, row: dropOperation == .on ? indexPath.item : -1) else { return false }
        DispatchQueue.main.async { self.onDrop?(drop.sources, drop.folder, drop.mode) }
        return true
    }

    private func drop(_ info: NSDraggingInfo, row: Int) -> (sources: [URL], folder: URL, mode: TransferMode)? {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        guard !OperationController.shared.isBusy,
              let sources = info.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL],
              let folder = row >= 0 && row < items.count ? items[row].url : currentFolder?(),
              var mode = OperationController.shared.operations.dropMode(
                for: sources, to: folder, forceCopy: NSEvent.modifierFlags.contains(.option))
        else { return nil }
        // Some apps only allow their files to be copied.
        if mode == .move && !info.draggingSourceOperationMask.contains(.move) { mode = .copy }
        return (sources, folder, mode)
    }

    // MARK: Context menu

    func menuNeedsUpdate(_ menu: NSMenu) { fill(menu, clicked: table.clickedRow) }

    private func fill(_ menu: NSMenu, clicked row: Int) {
        // Right-clicking outside the selection moves it, as in Explorer.
        if row < 0 {
            selectRows([])
        } else if !selectedRows.contains(row) {
            selectRows([row])
        }
        focus()
        menu.removeAllItems()
        contextMenu?().forEach(menu.addItem)
    }

    @objc private func refreshColors() {
        guard renaming == nil else { return }
        let selected = Set(selectedItems.map(\.name))
        reloadItems()
        select(names: selected)
    }

    @objc private func refreshCutMarks() {
        guard renaming == nil else { return }
        if !usesTable {
            for case let cell as FileGridItem in grid.visibleItems() {
                if let row = grid.indexPath(for: cell)?.item, row < items.count {
                    cell.view.alphaValue = opacity(of: items[row])
                }
            }
            return
        }
        let rows = table.rows(in: table.visibleRect)
        guard rows.length > 0 else { return }
        table.reloadData(forRowIndexes: IndexSet(integersIn: rows.location..<(rows.location + rows.length)),
                         columnIndexes: IndexSet(integersIn: 0..<table.numberOfColumns))
    }

    private func opacity(of item: FileItem) -> CGFloat {
        FileClipboard.shared.isCut(item.url) ? 0.4 : item.isHidden ? 0.55 : 1
    }

    // MARK: Icons and list

    func collectionView(_ collectionView: NSCollectionView, numberOfItemsInSection section: Int) -> Int {
        usesTable ? 0 : items.count
    }

    func collectionView(_ collectionView: NSCollectionView,
                        itemForRepresentedObjectAt indexPath: IndexPath) -> NSCollectionViewItem {
        let cell = collectionView.makeItem(withIdentifier: FileGridItem.identifier, for: indexPath)
        guard let cell = cell as? FileGridItem, indexPath.item < items.count else { return cell }
        let item = items[indexPath.item]
        cell.arrange(for: viewMode, zoom: zoom)
        cell.label.stringValue = item.name
        cell.view.toolTip = item.name
        cell.view.alphaValue = opacity(of: item)
        cell.icon.image = icon(for: item)
        cell.previewKey = nil
        if viewMode.showsPreviews && !item.isFolder {
            let size = CGFloat(viewMode.iconSize * zoom)
            let key = Thumbnails.shared.key(for: item, size: size)
            cell.previewKey = key
            if let preview = Thumbnails.shared.cached(key) {
                cell.icon.image = preview
            } else {
                Thumbnails.shared.load(item.url, size: size, key: key) { [weak cell] preview in
                    if cell?.previewKey == key { cell?.icon.image = preview }
                }
            }
        }
        return cell
    }

    func collectionView(_ collectionView: NSCollectionView, didSelectItemsAt indexPaths: Set<IndexPath>) {
        onSelectionChange?()
    }

    func collectionView(_ collectionView: NSCollectionView, didDeselectItemsAt indexPaths: Set<IndexPath>) {
        onSelectionChange?()
    }

    // MARK: Table

    func numberOfRows(in tableView: NSTableView) -> Int { usesTable ? items.count : 0 }

    func tableView(_ tableView: NSTableView, sortDescriptorsDidChange old: [NSSortDescriptor]) {
        guard let descriptor = tableView.sortDescriptors.first,
              let key = descriptor.key.flatMap(SortKey.init(rawValue:)) else { return }
        let selected = Set(selectedItems.map(\.name))
        sort = FileSort(key: key, ascending: descriptor.ascending)
        items = sort.sorted(items)
        reloadItems()
        select(names: selected)
        updateSideColumns()
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        updatePreviewColumn()
        onSelectionChange?()
    }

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
        cell.apply(zoom: zoom)
        cell.label.stringValue = text
        cell.label.alignment = key == .size ? .right : .natural
        cell.label.textColor = key == .name ? .labelColor : .secondaryLabelColor
        cell.imageView?.image = key == .name ? icon(for: item) : nil
        cell.alphaValue = opacity(of: item)
        cell.topInset = heading(row) == nil ? 0 : GroupRowView.headingHeight
        cell.showsChevron = isColumns && item.isFolder
        return cell
    }

    /// Icons are shared by extension; apps and other packages have their own.
    private func icon(for item: FileItem) -> NSImage {
        let ext = item.url.pathExtension.lowercased()
        let unique = ext == "app" || (item.isFolder && !ext.isEmpty)
        let color = item.isFolder ? FolderColorsModel.shared.colors.color(of: item.url) : nil
        let shared = unique ? item.url.path : item.isFolder ? "/folder" : "." + ext
        let key = (shared + (color.map { "#" + $0.rawValue } ?? "")) as NSString
        if let cached = icons.object(forKey: key) { return cached }
        let plain = NSWorkspace.shared.icon(forFile: item.url.path)
        let icon = color?.tint(plain) ?? plain
        icons.setObject(icon, forKey: key)
        return icon
    }
}
