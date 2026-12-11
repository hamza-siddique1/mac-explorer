import AppKit
import ExplorerCore

/// The shared folder colors; changes are saved at once.
final class FolderColorsModel {
    static let shared = FolderColorsModel()
    static let changed = Notification.Name("FolderColorsChanged")

    private(set) var colors = Storage.folderColors.load() ?? FolderColors()

    func set(_ color: FolderColor?, for urls: [URL]) {
        update { colors in urls.forEach { colors.set(color, for: $0) } }
    }

    /// After a move, rename or Trash. The undo steps, read backwards, say what went where.
    func follow(_ record: UndoRecord) {
        update { colors in
            record.steps.reversed().forEach { colors.move(from: $0.original, to: $0.current) }
        }
    }

    /// After an undo, for the steps that actually put something back.
    func followUndo(_ record: UndoRecord) {
        update { colors in
            for step in record.steps where FileManager.default.fileExists(atPath: step.original.path) {
                colors.move(from: step.current, to: step.original)
            }
        }
    }

    func forgetDeleted(_ urls: [URL]) {
        update { colors in
            for url in urls where !FileManager.default.fileExists(atPath: url.path) { colors.remove(url) }
        }
    }

    private func update(_ change: (inout FolderColors) -> Void) {
        let old = colors
        change(&colors)
        guard colors != old else { return }
        try? Storage.folderColors.save(colors)
        NotificationCenter.default.post(name: Self.changed, object: nil)
    }
}

extension FolderColor {
    var nsColor: NSColor {
        switch self {
        case .red: .systemRed
        case .orange: .systemOrange
        case .yellow: .systemYellow
        case .green: .systemGreen
        case .teal: .systemTeal
        case .purple: .systemPurple
        case .pink: .systemPink
        case .gray: .systemGray
        }
    }

    /// The folder icon in this color, keeping its shape and shading.
    func tint(_ icon: NSImage) -> NSImage {
        let color = nsColor
        return NSImage(size: icon.size, flipped: false) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.beginTransparencyLayer(auxiliaryInfo: nil)
            icon.draw(in: rect)
            color.set()
            rect.fill(using: .color)
            color.withAlphaComponent(0.35).set()
            rect.fill(using: .softLight)
            icon.draw(in: rect, from: .zero, operation: .destinationIn, fraction: 1)
            context.endTransparencyLayer()
            return true
        }
    }

    /// The dot shown in the menu.
    var swatch: NSImage {
        let color = nsColor
        return NSImage(size: NSSize(width: 12, height: 12), flipped: false) { rect in
            color.setFill()
            NSBezierPath(ovalIn: rect).fill()
            return true
        }
    }
}
