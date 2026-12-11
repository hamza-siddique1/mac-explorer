import AppKit
import ExplorerCore
import SwiftUI

/// Runs one file operation at a time in the background, with a progress sheet,
/// conflict questions, error reporting and undo.
final class OperationController {
    static let shared = OperationController()

    struct Context {
        let progress: (TransferProgress) -> Void
        let isCancelled: () -> Bool
        let resolve: (URL, URL) -> ConflictAnswer
    }

    private final class CancelFlag {
        private let lock = NSLock()
        private var value = false
        var isSet: Bool { lock.withLock { value } }
        func set() { lock.withLock { value = true } }
    }

    let operations = FileOperations()
    private(set) var isBusy = false
    private var history = UndoHistory()
    private let queue = DispatchQueue(label: "file.operations", qos: .userInitiated)

    var undoName: String? { history.nextName }

    func run(_ title: String, in window: NSWindow,
             work: @escaping (FileOperations, Context) -> OperationResult,
             completion: @escaping (OperationResult) -> Void) {
        guard !isBusy else { NSSound.beep(); return }
        isBusy = true

        let model = ProgressModel()
        let flag = CancelFlag()
        model.title = title
        model.onCancel = { flag.set() }
        var sheet: NSWindow?
        // Quick operations finish before the sheet would appear.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            guard self?.isBusy == true, window.attachedSheet == nil else { return }
            let panel = NSWindow(contentViewController: NSHostingController(rootView: ProgressSheet(model: model)))
            sheet = panel
            window.beginSheet(panel)
        }

        var lastUpdate = Date.distantPast
        let context = Context(
            progress: { progress in
                guard Date().timeIntervalSince(lastUpdate) > 0.1 else { return }
                lastUpdate = Date()
                DispatchQueue.main.async {
                    model.detail = progress.currentName
                    model.fraction = progress.totalBytes > 0
                        ? min(1, Double(progress.completedBytes) / Double(progress.totalBytes)) : nil
                }
            },
            isCancelled: { flag.isSet },
            resolve: { source, existing in
                DispatchQueue.main.sync { Alerts.askAboutConflict(source: source, existing: existing) }
            })

        let operations = self.operations
        queue.async {
            let result = work(operations, context)
            DispatchQueue.main.async {
                self.isBusy = false
                if let sheet { window.endSheet(sheet) }
                if let record = result.undo {
                    self.history.push(record)
                    FolderColorsModel.shared.follow(record)
                }
                completion(result)
                self.report(result.failures, title: title, in: window)
            }
        }
    }

    func undo(in window: NSWindow, completion: @escaping (OperationResult) -> Void) {
        guard !isBusy, let record = history.pop() else { NSSound.beep(); return }
        run("Undo \(record.name)", in: window, work: { operations, context in
            operations.undo(record, progress: context.progress, isCancelled: context.isCancelled)
        }, completion: { result in
            FolderColorsModel.shared.followUndo(record)
            completion(result)
        })
    }

    private func report(_ failures: [OperationFailure], title: String, in window: NSWindow) {
        guard !failures.isEmpty else { return }
        var message = failures.prefix(8).map(\.message).joined(separator: "\n")
        if failures.count > 8 { message += "\n…and \(failures.count - 8) more." }
        let heading = failures.count == 1 ? "\(title): 1 item failed" : "\(title): \(failures.count) items failed"
        Alerts.show(heading, message, in: window)
    }
}
