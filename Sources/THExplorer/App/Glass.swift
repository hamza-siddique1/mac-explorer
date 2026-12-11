import AppKit

/// The frosted backdrop of the window: whatever is behind it shows through, blurred.
final class GlassBackground: NSVisualEffectView {
    init() {
        super.init(frame: .zero)
        material = .hudWindow
        blendingMode = .behindWindow
        state = .followsWindowActiveState
        autoresizingMask = [.width, .height]
        let tint = TintView()
        tint.autoresizingMask = [.width, .height]
        addSubview(tint)
    }

    required init?(coder: NSCoder) { fatalError("not used") }
}

/// A soft wash of colour, so that the glass shows even over a plain desktop.
private final class TintView: NSView {
    override func draw(_ dirtyRect: NSRect) {
        NSGradient(colors: [NSColor.systemBlue.withAlphaComponent(0.22),
                            NSColor.systemPurple.withAlphaComponent(0.10),
                            NSColor.systemTeal.withAlphaComponent(0.18)])?.draw(in: bounds, angle: -35)
    }
}

/// A translucent rounded panel with a thin light edge, behind each pane.
final class GlassCard: NSView {
    static let radius: CGFloat = 12

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = Self.radius
        layer?.cornerCurve = .continuous
        layer?.borderWidth = 1
        autoresizingMask = [.width, .height]
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        let dark = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        layer?.backgroundColor = NSColor(white: dark ? 0.07 : 1, alpha: dark ? 0.62 : 0.6).cgColor
        layer?.borderColor = NSColor(white: 1, alpha: dark ? 0.12 : 0.7).cgColor
    }
}

/// A split view whose dividers are just a gap between the cards.
final class GapSplitView: NSSplitView {
    override var dividerThickness: CGFloat { 8 }
    override func drawDivider(in rect: NSRect) {}
}
