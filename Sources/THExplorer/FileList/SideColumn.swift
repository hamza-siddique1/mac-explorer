import AppKit
import ExplorerCore

/// A neighbouring folder in the Columns view: the parent on the left, or the
/// selected folder on the right. Clicking a folder there opens it.
final class SideColumn: NSScrollView, NSTableViewDataSource, NSTableViewDelegate, NSMenuDelegate {
    var onClick: ((_ folder: URL, _ item: FileItem) -> Void)?
    var icon: ((FileItem) -> NSImage)?
    /// The right-click menu for creating and pasting inside a folder.
    var menuItems: ((URL) -> [NSMenuItem])?

    private let table = NSTableView()
    private var folder: URL?
    private var items: [FileItem] = []
    private var grouped = false
    private var zoom = 1.0
    /// Bumped on each load so that a slow, outdated load is ignored.
    private var generation = 0

    init() {
        super.init(frame: .zero)
        table.addTableColumn(NSTableColumn(identifier: .init("name")))
        table.headerView = nil
        table.style = .inset
        table.backgroundColor = .clear
        table.refusesFirstResponder = true
        table.dataSource = self
        table.delegate = self
        table.target = self
        table.action = #selector(clicked)
        let menu = NSMenu()
        menu.delegate = self
        table.menu = menu
        documentView = table
        hasVerticalScroller = true
        drawsBackground = false
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func tile() {
        super.tile()
        table.sizeLastColumnToFit()
    }

    /// Nil empties the column.
    func show(_ newFolder: URL?, selected: URL?, includeHidden: Bool, sort: FileSort, zoom newZoom: Double) {
        generation += 1
        let current = generation
        if newFolder != folder {
            items = []
            table.reloadData()
        }
        folder = newFolder
        zoom = newZoom
        guard let newFolder else { return }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let loaded = sort.sorted((try? DirectoryLoader.load(newFolder, includeHidden: includeHidden)) ?? [])
            DispatchQueue.main.async {
                guard let self, current == self.generation else { return }
                self.items = loaded
                self.grouped = sort.key == .size
                self.table.rowHeight = (22 * self.zoom).rounded()
                self.table.reloadData()
                if let row = loaded.firstIndex(where: { $0.url.path == selected?.path }) {
                    self.table.selectRowIndexes([row], byExtendingSelection: false)
                    self.table.scrollRowToVisible(row)
                }
            }
        }
    }

    @objc private func clicked() {
        // The first click of a double-click already moved the columns, so the second
        // would land on whatever slid under the pointer.
        guard NSApp.currentEvent?.clickCount == 1 else { return }
        let row = table.clickedRow
        if let folder, row >= 0, row < items.count { onClick?(folder, items[row]) }
    }

    /// On a folder, the menu works inside it; elsewhere, inside this column's folder.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let row = table.clickedRow
        let clicked = row >= 0 && row < items.count && items[row].isFolder ? items[row].url : folder
        if let clicked { menuItems?(clicked).forEach(menu.addItem) }
    }

    private func heading(_ row: Int) -> String? {
        grouped ? SizeGroup.heading(at: row, in: items) : nil
    }

    func numberOfRows(in tableView: NSTableView) -> Int { items.count }

    func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
        tableView.rowHeight + (heading(row) == nil ? 0 : GroupRowView.headingHeight)
    }

    func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
        GroupRowView(heading: heading(row))
    }

    func tableView(_ tableView: NSTableView, viewFor column: NSTableColumn?, row: Int) -> NSView? {
        let cell = FileCell(identifier: .init("name"), hasIcon: true)
        let item = items[row]
        cell.apply(zoom: zoom)
        cell.label.stringValue = item.name
        cell.imageView?.image = icon?(item)
        cell.topInset = heading(row) == nil ? 0 : GroupRowView.headingHeight
        cell.showsChevron = item.isFolder
        cell.alphaValue = item.isHidden ? 0.55 : 1
        return cell
    }
}

/// A row that can carry a group heading above its file; the selection covers only the file.
final class GroupRowView: NSTableRowView {
    static let headingHeight: CGFloat = 26
    private let heading: String?

    init(heading: String?) {
        self.heading = heading
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func drawBackground(in dirtyRect: NSRect) {
        super.drawBackground(in: dirtyRect)
        heading?.draw(at: NSPoint(x: 18, y: 8), withAttributes: [
            .font: NSFont.systemFont(ofSize: 11, weight: .semibold),
            .foregroundColor: NSColor.secondaryLabelColor,
        ])
    }

    override func drawSelection(in dirtyRect: NSRect) {
        var rect = bounds.insetBy(dx: 10, dy: 0)
        if heading != nil {
            rect.origin.y += Self.headingHeight
            rect.size.height -= Self.headingHeight
        }
        (isEmphasized ? NSColor.selectedContentBackgroundColor
                      : .unemphasizedSelectedContentBackgroundColor).setFill()
        NSBezierPath(roundedRect: rect, xRadius: 5, yRadius: 5).fill()
    }
}
