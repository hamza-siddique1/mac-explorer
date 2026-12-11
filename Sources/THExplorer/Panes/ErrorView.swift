import AppKit

enum FullDiskAccess {
    static func openSettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!
        NSWorkspace.shared.open(url)
    }

    static func isPermissionError(_ error: Error) -> Bool {
        let error = error as NSError
        if error.domain == NSCocoaErrorDomain && error.code == NSFileReadNoPermissionError { return true }
        if let underlying = error.userInfo[NSUnderlyingErrorKey] as? NSError,
           underlying.domain == NSPOSIXErrorDomain {
            return underlying.code == Int(EPERM) || underlying.code == Int(EACCES)
        }
        return false
    }
}

/// Covers the file list when a folder cannot be read.
final class ErrorView: NSView {
    private let message = NSTextField(wrappingLabelWithString: "")
    private let button = NSButton(title: "Open Full Disk Access Settings", target: nil, action: nil)

    init() {
        super.init(frame: .zero)
        isHidden = true
        message.alignment = .center
        button.target = self
        button.action = #selector(openSettings)
        let stack = NSStackView(views: [message, button])
        stack.orientation = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            message.widthAnchor.constraint(lessThanOrEqualToConstant: 420),
        ])
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ error: Error) {
        let denied = FullDiskAccess.isPermissionError(error)
        message.stringValue = denied
            ? "Windows Explorer does not have permission to open this folder.\n\nTurn on Full Disk Access for Windows Explorer in System Settings → Privacy & Security, then reopen the app. Some system folders stay protected even then."
            : error.localizedDescription
        button.isHidden = !denied
        isHidden = false
    }

    @objc private func openSettings() { FullDiskAccess.openSettings() }
}
