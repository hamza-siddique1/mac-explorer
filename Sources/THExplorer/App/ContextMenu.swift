import AppKit
import ExplorerCore

private extension FileItem {
    var isZip: Bool { !isFolder && url.pathExtension.lowercased() == "zip" }
}

/// The right-click menu and the File menu. Items go to whichever pane has focus.
enum ContextMenu {
    private typealias P = PaneViewController

    static func items(for selection: [FileItem]) -> [NSMenuItem] {
        if !selection.isEmpty {
            let newTab = selection.contains(where: \.isFolder)
                ? [item("Open in New Tab", #selector(P.openInNewTab(_:))),
                   item("Add to Favourites", #selector(P.addToFavorites(_:))),
                   colorMenu(for: selection.filter(\.isFolder))] : []
            var zip = [item("Compress to ZIP", #selector(P.compressSelection(_:)))]
            if selection.allSatisfy(\.isZip) { zip.append(item("Extract ZIP", #selector(P.extractSelection(_:)))) }
            return [item("Open", #selector(P.openSelection(_:)))] + newTab + [.separator()] + zip + [
                .separator(),
                item("Cut", #selector(P.cut(_:))),
                item("Copy", #selector(P.copy(_:))),
                item("Paste", #selector(P.paste(_:))),
                .separator(),
                item("Copy to Other Pane", #selector(P.copyToOtherPane(_:))),
                item("Move to Other Pane", #selector(P.moveToOtherPane(_:))),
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
            viewSubmenu(),
            sortMenu(),
            item("Refresh", #selector(P.refresh(_:))),
            item("Add This Folder to Favourites", #selector(P.addToFavorites(_:))),
        ]
    }

    /// For a folder shown in a side column.
    static func items(inside folder: URL, target: PaneViewController) -> [NSMenuItem] {
        func entry(_ title: String, _ action: Selector) -> NSMenuItem {
            let entry = item(title, #selector(P.runInFolder(_:)))
            entry.target = target
            entry.representedObject = FolderCommand(folder: folder, action: action)
            return entry
        }
        let heading = NSMenuItem(title: "In “\(folder.lastPathComponent)”", action: nil, keyEquivalent: "")
        heading.isEnabled = false
        var items = [
            heading,
            entry("New Folder", #selector(P.newFolder(_:))),
            entry("New Blank File", #selector(P.newBlankFile(_:))),
            entry("New Text File (.txt)", #selector(P.newTextFile(_:))),
            entry("New PHP File (.php)", #selector(P.newPHPFile(_:))),
            entry("New HTML File (.html)", #selector(P.newHTMLFile(_:))),
            .separator(),
        ]
        if !FileClipboard.shared.urls.isEmpty { items.append(entry("Paste", #selector(P.paste(_:)))) }
        return items + [
            entry("Copy Path", #selector(P.copyPath(_:))),
            entry("Open in Terminal", #selector(P.openInTerminal(_:))),
        ]
    }

    /// Delete shortcuts are handled by the file list, so that text fields keep those keys.
    static func fileMenu() -> [NSMenuItem] {
        let folder = item("New Folder", #selector(P.newFolder(_:)))
        folder.keyEquivalent = "N"
        let tab = item("New Tab", #selector(P.newTab(_:)))
        tab.keyEquivalent = "t"
        let close = item("Close Tab", #selector(P.closeTab(_:)))
        close.keyEquivalent = "w"
        return [
            tab,
            close,
            .separator(),
            folder,
            newMenu(),
            .separator(),
            item("Open", #selector(P.openSelection(_:))),
            item("Rename", #selector(P.renameSelection(_:))),
            item("Move to Trash", #selector(P.moveSelectionToTrash(_:))),
            item("Delete Permanently…", #selector(P.deleteSelectionPermanently(_:))),
            .separator(),
            item("Compress to ZIP", #selector(P.compressSelection(_:))),
            item("Extract ZIP", #selector(P.extractSelection(_:))),
            .separator(),
            item("Copy to Other Pane", #selector(P.copyToOtherPane(_:))),
            item("Move to Other Pane", #selector(P.moveToOtherPane(_:))),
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

    private static func colorMenu(for folders: [FileItem]) -> NSMenuItem {
        // A color is ticked only if every selected folder has it.
        let current = Set(folders.map { FolderColorsModel.shared.colors.color(of: $0.url) })
        let menu = NSMenu(title: "Folder Color")
        for color in [nil] + FolderColor.allCases.map(Optional.some) {
            let choice = item(color?.title ?? "Default", #selector(P.chooseFolderColor(_:)))
            choice.representedObject = color?.rawValue
            choice.image = color?.swatch
            choice.state = current == [color] ? .on : .off
            menu.addItem(choice)
            if color == nil { menu.addItem(.separator()) }
        }
        let holder = NSMenuItem(title: "Folder Color", action: nil, keyEquivalent: "")
        holder.submenu = menu
        return holder
    }

    static func viewModeItems() -> [NSMenuItem] {
        ViewMode.allCases.enumerated().map { number, mode in
            let item = NSMenuItem(title: mode.title, action: #selector(PaneViewController.chooseViewMode(_:)),
                                  keyEquivalent: "\(number + 1)")
            item.keyEquivalentModifierMask = [.control, .shift]
            item.tag = number
            return item
        }
    }

    static func sortMenu() -> NSMenuItem {
        let menu = NSMenu(title: "Sort By")
        for (key, title) in [(SortKey.name, "Name"), (.modified, "Date Modified"), (.type, "Type"), (.size, "Size")] {
            let choice = item(title, #selector(P.chooseSort(_:)))
            choice.representedObject = key.rawValue
            menu.addItem(choice)
        }
        let holder = NSMenuItem(title: "Sort By", action: nil, keyEquivalent: "")
        holder.submenu = menu
        return holder
    }

    private static func viewSubmenu() -> NSMenuItem {
        let parent = NSMenuItem(title: "View", action: nil, keyEquivalent: "")
        parent.submenu = NSMenu(title: "View")
        viewModeItems().forEach { parent.submenu?.addItem($0) }
        return parent
    }

    private static func item(_ title: String, _ action: Selector) -> NSMenuItem {
        NSMenuItem(title: title, action: action, keyEquivalent: "")
    }
}
