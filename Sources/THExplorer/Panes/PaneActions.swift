import AppKit
import ExplorerCore

/// File commands. They act on the selection, or on the current folder.
extension PaneViewController {
    private var operations: OperationController { .shared }
    private var selection: [URL] { list.selectedItems.map(\.url) }
    var isEditingText: Bool { view.window?.firstResponder is NSText }

    @objc func openSelection(_ sender: Any?) { open(list.selectedItems) }

    @objc func cut(_ sender: Any?) {
        if !selection.isEmpty { FileClipboard.shared.cut(selection) }
    }

    @objc func copy(_ sender: Any?) {
        if !selection.isEmpty { FileClipboard.shared.copy(selection) }
    }

    @objc func paste(_ sender: Any?) {
        let sources = FileClipboard.shared.urls
        guard !sources.isEmpty else { NSSound.beep(); return }
        let isCut = FileClipboard.shared.isCut
        transfer(sources, to: currentFolder, mode: isCut ? .move : .copy) { result in
            if isCut { FileClipboard.shared.didMove(result.completed, of: sources) }
        }
    }

    @objc func copyToOtherPane(_ sender: Any?) { sendToOtherPane(.copy) }
    @objc func moveToOtherPane(_ sender: Any?) { sendToOtherPane(.move) }

    private func sendToOtherPane(_ mode: TransferMode) {
        guard !selection.isEmpty, let other = workspace?.otherPane(than: self) else { NSSound.beep(); return }
        transfer(selection, to: other.currentFolder, mode: mode) { [weak other] result in
            other?.reload(selecting: result.created)
        }
    }

    /// Copies or moves into `folder`: used by Paste, drag and drop, and the other-pane commands.
    func transfer(_ sources: [URL], to folder: URL, mode: TransferMode,
                  then: ((OperationResult) -> Void)? = nil) {
        guard let window = view.window else { return }
        operations.run(mode == .move ? "Moving" : "Copying", in: window, work: { operations, context in
            operations.transfer(sources, to: folder, mode: mode, resolve: context.resolve,
                                progress: context.progress, isCancelled: context.isCancelled)
        }, completion: { [weak self] result in
            // New items are selected if they landed in the folder on screen.
            let here = folder == self?.currentFolder
            self?.reload(selecting: here ? result.created : [])
            then?(result)
        })
    }

    @objc func renameSelection(_ sender: Any?) { list.beginRename() }

    func rename(_ url: URL, to name: String) {
        guard let window = view.window else { return }
        operations.run("Renaming", in: window, work: { operations, context in
            operations.rename(url, to: name, resolve: context.resolve)
        }, completion: { [weak self] result in
            self?.reload(selecting: result.created)
        })
    }

    @objc func moveSelectionToTrash(_ sender: Any?) {
        let urls = selection
        guard !urls.isEmpty, let window = view.window else { return }
        operations.run("Moving to Trash", in: window, work: { operations, context in
            operations.moveToTrash(urls, isCancelled: context.isCancelled)
        }, completion: { [weak self] _ in self?.reload() })
    }

    @objc func deleteSelectionPermanently(_ sender: Any?) {
        let urls = selection
        guard !urls.isEmpty, let window = view.window else { return }
        Alerts.confirmPermanentDelete(urls, in: window) { [weak self] in
            // Let the confirmation sheet close before a progress sheet may open.
            DispatchQueue.main.async {
                self?.operations.run("Deleting", in: window, work: { operations, context in
                    operations.deletePermanently(urls, isCancelled: context.isCancelled)
                }, completion: { _ in
                    FolderColorsModel.shared.forgetDeleted(urls)
                    self?.reload()
                })
            }
        }
    }

    @objc func undo(_ sender: Any?) {
        guard let window = view.window else { return }
        operations.undo(in: window) { [weak self] result in self?.reload(selecting: result.created) }
    }

    @objc func compressSelection(_ sender: Any?) {
        let urls = selection
        guard !urls.isEmpty, let window = view.window else { return }
        operations.run("Compressing", in: window, work: { operations, context in
            operations.compress(urls, isCancelled: context.isCancelled)
        }, completion: { [weak self] result in self?.reload(selecting: result.created) })
    }

    @objc func extractSelection(_ sender: Any?) {
        let urls = selection
        guard !urls.isEmpty, let window = view.window else { return }
        operations.run("Extracting", in: window, work: { operations, context in
            operations.extract(urls, isCancelled: context.isCancelled)
        }, completion: { [weak self] result in self?.reload(selecting: result.created) })
    }

    @objc func newFolder(_ sender: Any?) { create(.folder) }
    @objc func newBlankFile(_ sender: Any?) { create(.blank) }
    @objc func newTextFile(_ sender: Any?) { create(.text) }
    @objc func newPHPFile(_ sender: Any?) { create(.php) }
    @objc func newHTMLFile(_ sender: Any?) { create(.html) }

    private func create(_ kind: NewItemKind) {
        do {
            let url = try operations.operations.create(kind, in: currentFolder)
            reload(selecting: [url], thenRename: true)
        } catch {
            Alerts.show("Could not create “\(kind.defaultName)”", error.localizedDescription, in: view.window)
        }
    }

    /// The selected folders, or the current folder when nothing is selected.
    @objc func addToFavorites(_ sender: Any?) {
        let items = list.selectedItems
        let folders = items.isEmpty ? [currentFolder] : items.filter(\.isFolder).map(\.url)
        folders.forEach(FavoritesModel.shared.add)
    }

    /// Opens the folder, so you can see the result, then runs the command there.
    @objc func runInFolder(_ sender: NSMenuItem) {
        guard let command = sender.representedObject as? FolderCommand, !operations.isBusy else { return }
        if command.folder.path != currentFolder.path { navigate(to: command.folder) }
        perform(command.action, with: nil)
    }

    @objc func chooseFolderColor(_ sender: NSMenuItem) {
        let color = (sender.representedObject as? String).flatMap(FolderColor.init(rawValue:))
        FolderColorsModel.shared.set(color, for: list.selectedItems.filter(\.isFolder).map(\.url))
    }

    @objc func copyPath(_ sender: Any?) {
        let urls = selection.isEmpty ? [currentFolder] : selection
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(urls.map(\.path).joined(separator: "\n"), forType: .string)
    }

    @objc func openInTerminal(_ sender: Any?) {
        let items = list.selectedItems
        let folder = items.count == 1 && items[0].isFolder ? items[0].url : currentFolder
        guard let terminal = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal") else {
            Alerts.show("Terminal was not found", "", in: view.window)
            return
        }
        NSWorkspace.shared.open([folder], withApplicationAt: terminal, configuration: NSWorkspace.OpenConfiguration())
    }

    /// Whether a file command makes sense right now; nil if `action` is not a file command.
    func validateFileAction(_ item: NSMenuItem) -> Bool? {
        let count = list.selectionCount
        switch item.action {
        case #selector(cut(_:)), #selector(copy(_:)), #selector(openSelection(_:)),
             #selector(moveSelectionToTrash(_:)), #selector(deleteSelectionPermanently(_:)),
             #selector(compressSelection(_:)):
            return count > 0 && !isEditingText && !operations.isBusy
        case #selector(extractSelection(_:)):
            let zips = list.selectedItems.allSatisfy { !$0.isFolder && $0.url.pathExtension.lowercased() == "zip" }
            return count > 0 && zips && !isEditingText && !operations.isBusy
        case #selector(copyToOtherPane(_:)), #selector(moveToOtherPane(_:)):
            return count > 0 && (workspace?.paneCount ?? 1) > 1 && !isEditingText && !operations.isBusy
        case #selector(renameSelection(_:)):
            return count == 1 && !isEditingText && !operations.isBusy
        case #selector(paste(_:)):
            return !FileClipboard.shared.urls.isEmpty && !operations.isBusy
        case #selector(undo(_:)):
            item.title = operations.undoName.map { "Undo \($0)" } ?? "Undo"
            return operations.undoName != nil && !operations.isBusy
        case #selector(newFolder(_:)), #selector(newBlankFile(_:)), #selector(newTextFile(_:)),
             #selector(newPHPFile(_:)), #selector(newHTMLFile(_:)):
            return !isEditingText && !operations.isBusy
        default:
            return nil
        }
    }
}

/// A menu command aimed at a folder other than the one being shown.
struct FolderCommand {
    let folder: URL
    let action: Selector
}
