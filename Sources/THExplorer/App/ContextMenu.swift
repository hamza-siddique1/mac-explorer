import AppKit

/// The right-click menu and the File menu. Items go to whichever pane has focus.
enum ContextMenu {
    private typealias P = PaneViewController

    static func items(hasSelection: Bool) -> [NSMenuItem] {
        if hasSelection {
            return [
                item("Open", #selector(P.openSelection(_:))),
                .separator(),
                item("Cut", #selector(P.cut(_:))),
                item("Copy", #selector(P.copy(_:))),
                item("Paste", #selector(P.paste(_:))),
                .separator(),
                item("Rename", #selector(P.renameSelection(_:))),
                item("Move to Trash", #selector(P.moveSelectionToTrash(_:))),
                item("Delete Permanently…", #selector(P.deleteSelectionPermanently(_:))),
                .separator(),
                newMenu(),
                item("Copy Path", #selector(P.copyPath(_:))),
                item("Open in Terminal", #selector(P.openInTerminal(_:))),
            ]
        }
        return [
            item("Paste", #selector(P.paste(_:))),
            .separator(),
            newMenu(),
            item("Copy Path", #selector(P.copyPath(_:))),
            item("Open in Terminal", #selector(P.openInTerminal(_:))),
            item("Refresh", #selector(P.refresh(_:))),
        ]
    }

    /// Delete shortcuts are handled by the file list, so that text fields keep those keys.
    static func fileMenu() -> [NSMenuItem] {
        let folder = item("New Folder", #selector(P.newFolder(_:)))
        folder.keyEquivalent = "N"
        return [
            folder,
            newMenu(),
            .separator(),
            item("Open", #selector(P.openSelection(_:))),
            item("Rename", #selector(P.renameSelection(_:))),
            item("Move to Trash", #selector(P.moveSelectionToTrash(_:))),
            item("Delete Permanently…", #selector(P.deleteSelectionPermanently(_:))),
            .separator(),
            item("Copy Path", #selector(P.copyPath(_:))),
            item("Open in Terminal", #selector(P.openInTerminal(_:))),
        ]
    }

    private static func newMenu() -> NSMenuItem {
        let menu = NSMenu(title: "New")
        [
            item("Folder", #selector(P.newFolder(_:))),
            .separator(),
            item("Blank File", #selector(P.newBlankFile(_:))),
            item("Text File (.txt)", #selector(P.newTextFile(_:))),
            item("PHP File (.php)", #selector(P.newPHPFile(_:))),
            item("HTML File (.html)", #selector(P.newHTMLFile(_:))),
        ].forEach(menu.addItem)
        let holder = NSMenuItem(title: "New", action: nil, keyEquivalent: "")
        holder.submenu = menu
        return holder
    }

    private static func item(_ title: String, _ action: Selector) -> NSMenuItem {
        NSMenuItem(title: title, action: action, keyEquivalent: "")
    }
}
