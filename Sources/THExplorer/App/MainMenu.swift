import AppKit

enum MainMenu {
    static func build() -> NSMenu {
        let main = NSMenu()

        add(to: main, title: "TH Explorer", items: [
            item("About TH Explorer", #selector(NSApplication.orderFrontStandardAboutPanel(_:))),
            item("Full Disk Access…", #selector(PaneViewController.openFullDiskAccessSettings(_:))),
            .separator(),
            item("Hide TH Explorer", #selector(NSApplication.hide(_:)), "h"),
            item("Quit TH Explorer", #selector(NSApplication.terminate(_:)), "q"),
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
        add(to: main, title: "View", items: [
            item("Show Hidden Files", #selector(PaneViewController.toggleHiddenFiles(_:)), "."  , [.command, .shift]),
            item("Refresh", #selector(PaneViewController.refresh(_:)), "r"),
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
            item("Close", #selector(NSWindow.performClose(_:)), "w"),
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
