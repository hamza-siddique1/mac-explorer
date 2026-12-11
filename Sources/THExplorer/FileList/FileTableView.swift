import AppKit

/// Offers key presses to the owner first. Only receives them while the list has focus,
/// so text fields keep their normal editing keys.
final class FileTableView: NSTableView {
    var onKey: ((NSEvent) -> Bool)?

    /// Command shortcuts such as Cmd+Delete, only while the list itself has focus.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if window?.firstResponder === self, event.modifierFlags.contains(.command), onKey?(event) == true {
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    override func keyDown(with event: NSEvent) {
        if onKey?(event) != true { super.keyDown(with: event) }
    }
}

final class FileCell: NSTableCellView {
    let label = NSTextField(labelWithString: "")
    private var iconSize: [NSLayoutConstraint] = []
    private var vertical: [NSLayoutConstraint] = []
    private let chevron = NSImageView()
    private var labelEnd: NSLayoutConstraint!

    /// Space taken by a group heading above the file.
    var topInset: CGFloat = 0 {
        didSet { vertical.forEach { $0.constant = topInset / 2 } }
    }

    /// Marks folders in the Columns view.
    var showsChevron = false {
        didSet {
            chevron.isHidden = !showsChevron
            labelEnd.constant = showsChevron ? -18 : -2
        }
    }

    func apply(zoom: Double) {
        label.font = .systemFont(ofSize: NSFont.systemFontSize * zoom)
        iconSize.forEach { $0.constant = (16 * zoom).rounded() }
    }

    init(identifier: NSUserInterfaceItemIdentifier, hasIcon: Bool) {
        super.init(frame: .zero)
        self.identifier = identifier
        label.lineBreakMode = .byTruncatingMiddle
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        textField = label

        var leading = leadingAnchor
        if hasIcon {
            let icon = NSImageView()
            icon.translatesAutoresizingMaskIntoConstraints = false
            addSubview(icon)
            imageView = icon
            icon.imageScaling = .scaleProportionallyUpOrDown
            iconSize = [icon.widthAnchor.constraint(equalToConstant: 16),
                        icon.heightAnchor.constraint(equalToConstant: 16)]
            vertical.append(icon.centerYAnchor.constraint(equalTo: centerYAnchor))
            NSLayoutConstraint.activate(iconSize + [
                icon.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
            ])
            leading = icon.trailingAnchor
        }
        chevron.image = NSImage(systemSymbolName: "chevron.right", accessibilityDescription: nil)
        chevron.contentTintColor = .tertiaryLabelColor
        chevron.isHidden = true
        chevron.translatesAutoresizingMaskIntoConstraints = false
        addSubview(chevron)
        labelEnd = label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2)
        vertical.append(label.centerYAnchor.constraint(equalTo: centerYAnchor))
        vertical.append(chevron.centerYAnchor.constraint(equalTo: centerYAnchor))
        NSLayoutConstraint.activate(vertical + [
            label.leadingAnchor.constraint(equalTo: leading, constant: 4),
            labelEnd,
            chevron.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            chevron.widthAnchor.constraint(equalToConstant: 8),
        ])
    }

    required init?(coder: NSCoder) { fatalError("not used") }
}
