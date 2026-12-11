import AppKit
import ExplorerCore

enum Alerts {
    static func show(_ title: String, _ message: String, in window: NSWindow?) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        if let window { alert.beginSheetModal(for: window) } else { alert.runModal() }
    }

    static func askAboutConflict(source: URL, existing: URL) -> ConflictAnswer {
        let alert = NSAlert()
        alert.messageText = "“\(existing.lastPathComponent)” already exists in “\(existing.deletingLastPathComponent().lastPathComponent)”."
        alert.informativeText = "Replace moves the existing item to the Trash. Keep Both gives the new item a numbered name."
        alert.addButton(withTitle: "Keep Both")
        alert.addButton(withTitle: "Replace").hasDestructiveAction = true
        alert.addButton(withTitle: "Skip")
        alert.addButton(withTitle: "Cancel").keyEquivalent = "\u{1b}"
        alert.showsSuppressionButton = true
        alert.suppressionButton?.title = "Do this for all conflicts"
        let response = alert.runModal()
        let choice: ConflictChoice
        switch response {
        case .alertFirstButtonReturn: choice = .keepBoth
        case .alertSecondButtonReturn: choice = .replace
        case .alertThirdButtonReturn: choice = .skip
        default: choice = .cancel
        }
        return ConflictAnswer(choice, applyToAll: alert.suppressionButton?.state == .on)
    }

    /// Cancel is the default, so Enter never deletes.
    static func confirmPermanentDelete(_ urls: [URL], in window: NSWindow, then delete: @escaping () -> Void) {
        let alert = NSAlert()
        alert.alertStyle = .critical
        alert.messageText = urls.count == 1
            ? "Permanently delete “\(urls[0].lastPathComponent)”?"
            : "Permanently delete \(urls.count) items?"
        alert.informativeText = "This cannot be undone."
        let confirm = alert.addButton(withTitle: "Delete")
        confirm.hasDestructiveAction = true
        confirm.keyEquivalent = ""
        alert.addButton(withTitle: "Cancel").keyEquivalent = "\r"
        alert.beginSheetModal(for: window) { response in
            if response == .alertFirstButtonReturn { delete() }
        }
    }
}
