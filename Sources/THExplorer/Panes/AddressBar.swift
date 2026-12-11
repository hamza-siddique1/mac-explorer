import AppKit
import ExplorerCore

/// Shows the path as clickable breadcrumbs; click the empty space (or press Cmd+L) to type a path.
final class AddressBar: NSView, NSTextFieldDelegate {
    var onNavigate: ((URL) -> Void)?
    var onSubmit: ((String) -> Void)?
    var onEndEditing: (() -> Void)?

    private let crumbs = NSStackView()
    private let field = NSTextField()
    private var folder = URL(fileURLWithPath: "/")
    private var crumbURLs: [URL] = []

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 8
        layer?.borderWidth = 1
        layer?.masksToBounds = true
        setContentHuggingPriority(.defaultLow, for: .horizontal)
        setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        crumbs.spacing = 0
        field.delegate = self
        field.isHidden = true
        field.lineBreakMode = .byTruncatingHead
        field.usesSingleLineMode = true
        field.cell?.isScrollable = true

        for subview in [crumbs, field] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            addSubview(subview)
        }
        NSLayoutConstraint.activate([
            crumbs.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            crumbs.centerYAnchor.constraint(equalTo: centerYAnchor),
            field.leadingAnchor.constraint(equalTo: leadingAnchor),
            field.trailingAnchor.constraint(equalTo: trailingAnchor),
            field.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func updateLayer() {
        layer?.borderColor = NSColor.separatorColor.cgColor
        layer?.backgroundColor = NSColor.controlBackgroundColor.withAlphaComponent(0.45).cgColor
    }

    override var wantsUpdateLayer: Bool { true }

    func show(_ folder: URL) {
        self.folder = folder
        endEditing()
        rebuild()
    }

    func beginEditing() {
        field.stringValue = folder.path
        field.isHidden = false
        crumbs.isHidden = true
        window?.makeFirstResponder(field)
        field.currentEditor()?.selectAll(nil)
    }

    private func endEditing() {
        field.isHidden = true
        crumbs.isHidden = false
    }

    override func mouseDown(with event: NSEvent) { beginEditing() }

    override func layout() {
        super.layout()
        rebuild()
    }

    private var builtFor: (URL, CGFloat)?

    /// Fills the bar from the right, replacing leading folders with “…” when space runs out.
    private func rebuild() {
        if let builtFor, builtFor == (folder, bounds.width) { return }
        builtFor = (folder, bounds.width)
        crumbs.arrangedSubviews.forEach { $0.removeFromSuperview() }
        crumbURLs = PathInput.breadcrumbs(for: folder)

        var buttons: [NSButton] = []
        var width: CGFloat = 0
        // Leave some empty space on the right to click on.
        let available = max(bounds.width - 70, 80)
        var firstShown = crumbURLs.count
        for index in crumbURLs.indices.reversed() {
            let url = crumbURLs[index]
            let title = url.path == "/" ? "Macintosh HD" : url.lastPathComponent
            let button = crumbButton(title, tag: index)
            width += button.intrinsicContentSize.width + 12
            if width > available, !buttons.isEmpty { break }
            buttons.insert(button, at: 0)
            firstShown = index
        }
        if firstShown > 0 { buttons.insert(crumbButton("…", tag: firstShown - 1), at: 0) }

        for (position, button) in buttons.enumerated() {
            if position > 0 {
                let separator = NSTextField(labelWithString: "›")
                separator.textColor = .tertiaryLabelColor
                crumbs.addArrangedSubview(separator)
            }
            crumbs.addArrangedSubview(button)
        }
    }

    private func crumbButton(_ title: String, tag: Int) -> NSButton {
        let button = NSButton(title: title, target: self, action: #selector(crumbClicked(_:)))
        button.isBordered = false
        button.tag = tag
        button.refusesFirstResponder = true
        button.lineBreakMode = .byTruncatingMiddle
        return button
    }

    @objc private func crumbClicked(_ sender: NSButton) {
        onNavigate?(crumbURLs[sender.tag])
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.insertNewline(_:)):
            let text = field.stringValue
            endEditing()
            onEndEditing?()
            onSubmit?(text)
            return true
        case #selector(NSResponder.cancelOperation(_:)):
            endEditing()
            onEndEditing?()
            return true
        default:
            return false
        }
    }

    func controlTextDidEndEditing(_ notification: Notification) { endEditing() }
}
