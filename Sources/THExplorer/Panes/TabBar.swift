import AppKit

/// The row of tabs above a pane's address bar.
final class TabBar: NSView {
    var onSelect: ((Int) -> Void)?
    var onClose: ((Int) -> Void)?
    var onNew: (() -> Void)?

    private let stack = NSStackView()

    init() {
        super.init(frame: .zero)
        stack.spacing = 2
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        let add = NSButton(image: NSImage(systemSymbolName: "plus", accessibilityDescription: "New Tab")!,
                           target: self, action: #selector(newClicked))
        add.isBordered = false
        add.toolTip = "New Tab"
        add.refusesFirstResponder = true
        add.translatesAutoresizingMaskIntoConstraints = false
        addSubview(add)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 28),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.heightAnchor.constraint(equalToConstant: 24),
            add.leadingAnchor.constraint(equalTo: stack.trailingAnchor, constant: 6),
            add.centerYAnchor.constraint(equalTo: stack.centerYAnchor),
            add.widthAnchor.constraint(equalToConstant: 22),
            add.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -8),
        ])
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ titles: [String], active: Int) {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        var previous: NSView?
        for (index, title) in titles.enumerated() {
            let tab = TabItemView(title: title, isActive: index == active, canClose: titles.count > 1)
            tab.onSelect = { [weak self] in self?.onSelect?(index) }
            tab.onClose = { [weak self] in self?.onClose?(index) }
            stack.addArrangedSubview(tab)
            // Tabs share the space equally and shrink when there are many.
            if let previous { tab.widthAnchor.constraint(equalTo: previous.widthAnchor).isActive = true }
            previous = tab
        }
    }

    @objc private func newClicked() { onNew?() }
}

private final class TabItemView: NSView {
    var onSelect: (() -> Void)?
    var onClose: (() -> Void)?
    private let isActive: Bool

    init(title: String, isActive: Bool, canClose: Bool) {
        self.isActive = isActive
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 5
        layer?.maskedCorners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        toolTip = title
        setAccessibilityElement(true)
        setAccessibilityRole(.radioButton)
        setAccessibilityLabel(title)

        let label = NSTextField(labelWithString: title)
        label.lineBreakMode = .byTruncatingTail
        label.font = .systemFont(ofSize: NSFont.smallSystemFontSize, weight: isActive ? .semibold : .regular)
        label.textColor = isActive ? .labelColor : .secondaryLabelColor
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let close = NSButton(image: NSImage(systemSymbolName: "xmark", accessibilityDescription: "Close Tab")!,
                             target: self, action: #selector(closeClicked))
        close.isBordered = false
        close.imageScaling = .scaleProportionallyDown
        close.refusesFirstResponder = true
        close.isHidden = !canClose

        for subview in [label, close] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            addSubview(subview)
        }
        let preferredWidth = widthAnchor.constraint(equalToConstant: 180)
        preferredWidth.priority = .defaultLow
        NSLayoutConstraint.activate([
            preferredWidth,
            widthAnchor.constraint(greaterThanOrEqualToConstant: 36),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            label.trailingAnchor.constraint(lessThanOrEqualTo: close.leadingAnchor, constant: -2),
            close.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            close.centerYAnchor.constraint(equalTo: centerYAnchor),
            close.widthAnchor.constraint(equalToConstant: 12),
            close.heightAnchor.constraint(equalToConstant: 12),
        ])
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.backgroundColor = (isActive ? NSColor.unemphasizedSelectedContentBackgroundColor
                                           : NSColor.quaternaryLabelColor.withAlphaComponent(0.08)).cgColor
    }

    override func mouseDown(with event: NSEvent) { onSelect?() }

    /// Middle click closes, as in Explorer.
    override func otherMouseDown(with event: NSEvent) { onClose?() }

    override func accessibilityPerformPress() -> Bool {
        onSelect?()
        return true
    }

    @objc private func closeClicked() { onClose?() }
}
