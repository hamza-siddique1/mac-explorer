import AppKit
import ExplorerCore

/// Sidebar on the left, panes on the right.
final class MainViewController: NSSplitViewController {
    let workspace: WorkspaceViewController
    private let sidebar = SidebarViewController()

    init(session: SessionState?) {
        workspace = WorkspaceViewController(session: session)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        let side = NSSplitViewItem(sidebarWithViewController: sidebar)
        side.minimumThickness = 170
        side.maximumThickness = 320
        addSplitViewItem(side)
        addSplitViewItem(NSSplitViewItem(viewController: workspace))
        splitView.autosaveName = "Sidebar"
        sidebar.onOpen = { [weak self] in
            self?.workspace.activePane.navigate(to: $0)
            self?.workspace.activePane.focusList()
        }
        sidebar.onOpenInNewTab = { [weak self] in
            self?.workspace.activePane.openTab(TabState(folder: $0))
        }
    }
}
