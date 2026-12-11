import AppKit
import ExplorerCore

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var window: NSWindow!
    private var main: MainViewController!
    private var lastSaved: SessionState?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = MainMenu.build()

        let session = Storage.session.load()
        main = MainViewController(session: session)
        main.view.frame = NSRect(x: 0, y: 0, width: 1100, height: 660)
        let workspace = main.workspace
        window = NSWindow(contentViewController: main)
        _ = workspace.view
        window.title = "Windows Explorer"
        window.delegate = self
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        // Let the frosted backdrop continue up behind the title bar.
        window.titlebarAppearsTransparent = true
        window.toolbar = workspace.makeToolbar()
        window.toolbarStyle = .unifiedCompact
        window.setContentSize(NSSize(width: 1100, height: 660))
        window.contentMinSize = NSSize(width: 700, height: 360)
        window.center()
        window.setFrameAutosaveName("MainWindow")
        window.makeKeyAndOrderFront(nil)
        workspace.activePane.focusList()
        NSApp.activate(ignoringOtherApps: true)
        // Saved regularly as well as on quit, so a crash or forced quit loses little.
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.saveSession() }
    }

    func applicationWillTerminate(_ notification: Notification) { saveSession() }

    private func saveSession() {
        let state = main.workspace.snapshot()
        guard state != lastSaved, (try? Storage.session.save(state)) != nil else { return }
        lastSaved = state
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
