import AppKit
import ExplorerCore

/// The icon and list views.
final class FileGridView: NSCollectionView {
    var onKey: ((NSEvent) -> Bool)?
    var onDoubleClick: ((Int) -> Void)?
    /// Builds the right-click menu; the index is nil for empty space.
    var onContextMenu: ((Int?) -> NSMenu)?

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if window?.firstResponder === self, event.modifierFlags.contains(.command), onKey?(event) == true {
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    override func keyDown(with event: NSEvent) {
        if onKey?(event) != true { super.keyDown(with: event) }
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        super.mouseDown(with: event)
        if event.clickCount == 2, let index = index(at: event) { onDoubleClick?(index) }
    }

    override func menu(for event: NSEvent) -> NSMenu? { onContextMenu?(index(at: event)) }

    private func index(at event: NSEvent) -> Int? {
        indexPathForItem(at: convert(event.locationInWindow, from: nil))?.item
    }
}

/// One file: an icon with its name underneath, or beside it in the small views.
final class FileGridItem: NSCollectionViewItem {
    static let identifier = NSUserInterfaceItemIdentifier("file")

    let icon = NSImageView()
    let label = NSTextField(labelWithString: "")
    /// The file whose preview is wanted, so that a late one is not shown on a reused item.
    var previewKey: String?
    private var arrangement: [NSLayoutConstraint] = []

    static func size(for mode: ViewMode, zoom: Double) -> NSSize {
        let icon = (mode.iconSize * zoom).rounded()
        if mode.showsPreviews {
            return NSSize(width: max(icon + 24, 96 * zoom), height: icon + 44 * zoom)
        }
        return NSSize(width: 240 * zoom, height: (22 * zoom).rounded())
    }

    override func loadView() {
        view = SelectionView()
        icon.imageScaling = .scaleProportionallyUpOrDown
        // Dragging an icon drags the file, not the picture.
        icon.unregisterDraggedTypes()
        for subview in [icon, label] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(subview)
        }
        imageView = icon
        textField = label
    }

    func arrange(for mode: ViewMode, zoom: Double) {
        NSLayoutConstraint.deactivate(arrangement)
        let size = (mode.iconSize * zoom).rounded()
        let below = mode.showsPreviews
        label.font = .systemFont(ofSize: (below ? NSFont.smallSystemFontSize : NSFont.systemFontSize) * zoom)
        label.alignment = below ? .center : .natural
        label.maximumNumberOfLines = below ? 2 : 1
        label.cell?.wraps = below
        label.cell?.truncatesLastVisibleLine = true
        label.lineBreakMode = below ? .byWordWrapping : .byTruncatingMiddle
        arrangement = [icon.widthAnchor.constraint(equalToConstant: size),
                       icon.heightAnchor.constraint(equalToConstant: size)]
        arrangement += below ? [
            icon.topAnchor.constraint(equalTo: view.topAnchor, constant: 4),
            icon.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            label.topAnchor.constraint(equalTo: icon.bottomAnchor, constant: 4),
            label.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 4),
            label.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -4),
        ] : [
            icon.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 4),
            icon.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            label.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 5),
            label.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -4),
            label.centerYAnchor.constraint(equalTo: view.centerYAnchor),
        ]
        NSLayoutConstraint.activate(arrangement)
    }

    override var isSelected: Bool {
        didSet { (view as? SelectionView)?.isSelected = isSelected }
    }

    override var highlightState: NSCollectionViewItem.HighlightState {
        didSet { (view as? SelectionView)?.isDropTarget = highlightState == .asDropTarget }
    }
}

private final class SelectionView: NSView {
    var isSelected = false { didSet { needsDisplay = true } }
    var isDropTarget = false { didSet { needsDisplay = true } }

    override func draw(_ dirtyRect: NSRect) {
        guard isSelected || isDropTarget else { return }
        NSColor.controlAccentColor.withAlphaComponent(0.35).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 6, yRadius: 6).fill()
    }
}
