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
            NSLayoutConstraint.activate(iconSize + [
                icon.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
                icon.centerYAnchor.constraint(equalTo: centerYAnchor),
            ])
            leading = icon.trailingAnchor
        }
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leading, constant: 4),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("not used") }
}
