import AppKit

enum MainMenu {
    static func build() -> NSMenu {
        let main = NSMenu()

        add(to: main, title: "Mac Explorer", items: [
            item("About Mac Explorer", #selector(NSApplication.orderFrontStandardAboutPanel(_:))),
            item("Full Disk Access…", #selector(PaneViewController.openFullDiskAccessSettings(_:))),
            .separator(),
            item("Hide Mac Explorer", #selector(NSApplication.hide(_:)), "h"),
            item("Quit Mac Explorer", #selector(NSApplication.terminate(_:)), "q"),
        ])
        add(to: main, title: "File", items: ContextMenu.fileMenu())
        // Standard editing commands, so that text fields behave normally.
        add(to: main, title: "Edit", items: [
            item("Undo", Selector(("undo:")), "z"),
            item("Redo", Selector(("redo:")), "Z"),
            .separator(),
            item("Cut", #selector(NSText.cut(_:)), "x"),
            item("Copy", #selector(NSText.copy(_:)), "c"),
            item("Paste", #selector(NSText.paste(_:)), "v"),
            item("Select All", #selector(NSText.selectAll(_:)), "a"),
        ])
        add(to: main, title: "View", items: WorkspaceViewController.layoutMenuItems() + [.separator()] + ContextMenu.viewModeItems() + [ContextMenu.sortMenu()] + [
            .separator(),
            item("Show Sidebar", #selector(NSSplitViewController.toggleSidebar(_:)), "s", [.command, .option]),
            item("Show Hidden Files", #selector(PaneViewController.toggleHiddenFiles(_:)), "."  , [.command, .shift]),
            item("Refresh", #selector(PaneViewController.refresh(_:)), "r"),
            .separator(),
            item("Zoom In", #selector(PaneViewController.zoomIn(_:)), "+", [.control]),
            item("Zoom Out", #selector(PaneViewController.zoomOut(_:)), "-", [.control]),
            item("Actual Size", #selector(PaneViewController.actualSize(_:)), "0", [.control]),
        ])
        add(to: main, title: "Go", items: [
            item("Back", #selector(PaneViewController.goBack(_:)), "["),
            item("Forward", #selector(PaneViewController.goForward(_:)), "]"),
            item("Enclosing Folder", #selector(PaneViewController.goUp(_:)),
                 String(UnicodeScalar(NSUpArrowFunctionKey)!)),
            .separator(),
            item("Edit Address", #selector(PaneViewController.editAddress(_:)), "l"),
        ])
        add(to: main, title: "Window", items: [
            item("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"),
            item("Next Pane", #selector(WorkspaceViewController.focusNextPane(_:))),
            item("Previous Pane", #selector(WorkspaceViewController.focusPreviousPane(_:))),
        ] + (0..<4).map { number in
            let pane = item("Pane \(number + 1)", #selector(WorkspaceViewController.focusPane(_:)), "\(number + 1)")
            pane.tag = number
            return pane
        } + [
            .separator(),
            item("Close Window", #selector(NSWindow.performClose(_:)), "W"),
            .separator(),
            item("Show Next Tab", #selector(PaneViewController.showNextTab(_:)), "\t", .control),
            item("Show Previous Tab", #selector(PaneViewController.showPreviousTab(_:)), "\u{19}", [.control, .shift]),
        ])
        return main
    }

    private static func add(to main: NSMenu, title: String, items: [NSMenuItem]) {
        let menu = NSMenu(title: title)
        items.forEach(menu.addItem)
        let holder = NSMenuItem()
        holder.submenu = menu
        main.addItem(holder)
    }

    private static func item(_ title: String, _ action: Selector, _ key: String = "",
                             _ modifiers: NSEvent.ModifierFlags = .command) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = modifiers
        return item
    }
}
