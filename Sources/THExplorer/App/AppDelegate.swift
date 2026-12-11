import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var window: NSWindow!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = MainMenu.build()

        let pane = PaneViewController(folder: FileManager.default.homeDirectoryForCurrentUser)
        window = NSWindow(contentViewController: pane)
        window.title = "TH Explorer"
        window.delegate = self
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.setContentSize(NSSize(width: 960, height: 620))
        window.contentMinSize = NSSize(width: 520, height: 300)
        window.center()
        window.setFrameAutosaveName("MainWindow")
        window.makeKeyAndOrderFront(nil)
        pane.focusList()
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool { allowQuit() }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        allowQuit() ? .terminateNow : .terminateCancel
    }

    /// Quitting in the middle of a file operation could leave it half done.
    private func allowQuit() -> Bool {
        guard OperationController.shared.isBusy else { return true }
        NSSound.beep()
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
