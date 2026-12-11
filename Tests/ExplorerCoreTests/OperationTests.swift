import Foundation
import Testing
@testable import ExplorerCore

/// Stands in for the Trash, so tests never touch the real one.
private struct FolderTrash: Trashing {
    let folder: URL

    func trash(_ url: URL) throws -> URL {
        let target = folder.appendingPathComponent("\(UUID().uuidString)-\(url.lastPathComponent)")
        try FileManager.default.moveItem(at: url, to: target)
        return target
    }
}

private struct Sandbox {
    let temp: TempFolder
    let source: URL
    let target: URL
    var operations: FileOperations

    init() throws {
        temp = try TempFolder()
        source = try temp.folder("source")
        target = try temp.folder("target")
        operations = FileOperations(trash: FolderTrash(folder: try temp.folder("trash")))
    }

    /// Makes every move take the copy-then-delete route used between drives.
    mutating func pretendDifferentDrives() { operations.isSameVolume = { _, _ in false } }

    @discardableResult
    func write(_ path: String, _ text: String) throws -> URL {
        let url = temp.url.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
        return url
    }

    func read(_ path: String) -> String? {
        try? String(contentsOf: temp.url.appendingPathComponent(path), encoding: .utf8)
    }

    func names(_ folder: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).sorted()
    }
}

private func answer(_ choice: ConflictChoice) -> (URL, URL) -> ConflictAnswer {
    { _, _ in ConflictAnswer(choice) }
}

private let noConflict: (URL, URL) -> ConflictAnswer = { _, existing in
    Issue.record("unexpected conflict for \(existing.lastPathComponent)")
    return ConflictAnswer(.cancel)
}

@Suite struct TransferTests {
    @Test func copyKeepsSource() throws {
        let box = try Sandbox()
        let file = try box.write("source/a.txt", "A")
        let result = box.operations.transfer([file], to: box.target, mode: .copy, resolve: noConflict)
        #expect(result.failures.isEmpty)
        #expect(box.read("source/a.txt") == "A")
        #expect(box.read("target/a.txt") == "A")
        #expect(result.undo == nil)
    }

    @Test func moveFolderAndUndo() throws {
        let box = try Sandbox()
        try box.write("source/dir/inner/a.txt", "A")
        let dir = box.source.appendingPathComponent("dir")
        let result = box.operations.transfer([dir], to: box.target, mode: .move, resolve: noConflict)
        #expect(box.read("target/dir/inner/a.txt") == "A")
        #expect(box.names(box.source).isEmpty)

        let undone = box.operations.undo(try #require(result.undo))
        #expect(undone.failures.isEmpty)
        #expect(box.read("source/dir/inner/a.txt") == "A")
        #expect(box.names(box.target).isEmpty)
    }

    @Test func skipLeavesBothAlone() throws {
        let box = try Sandbox()
        let file = try box.write("source/a.txt", "new")
        try box.write("target/a.txt", "old")
        let result = box.operations.transfer([file], to: box.target, mode: .move, resolve: answer(.skip))
        #expect(box.read("source/a.txt") == "new")
        #expect(box.read("target/a.txt") == "old")
        #expect(result.completed.isEmpty)
    }

    @Test func keepBothNumbersTheNewOne() throws {
        let box = try Sandbox()
        let file = try box.write("source/a.txt", "new")
        try box.write("target/a.txt", "old")
        _ = box.operations.transfer([file], to: box.target, mode: .copy, resolve: answer(.keepBoth))
        #expect(box.read("target/a.txt") == "old")
        #expect(box.read("target/a (2).txt") == "new")
    }

    @Test func replaceThenUndoRestoresBoth() throws {
        let box = try Sandbox()
        let file = try box.write("source/a.txt", "new")
        try box.write("target/a.txt", "old")
        let result = box.operations.transfer([file], to: box.target, mode: .move, resolve: answer(.replace))
        #expect(box.read("target/a.txt") == "new")
        _ = box.operations.undo(try #require(result.undo))
        #expect(box.read("source/a.txt") == "new")
        #expect(box.read("target/a.txt") == "old")
    }

    @Test func applyToAllAsksOnce() throws {
        let box = try Sandbox()
        let files = [try box.write("source/a", "1"), try box.write("source/b", "2")]
        try box.write("target/a", "x")
        try box.write("target/b", "y")
        var asked = 0
        _ = box.operations.transfer(files, to: box.target, mode: .copy) { _, _ in
            asked += 1
            return ConflictAnswer(.replace, applyToAll: true)
        }
        #expect(asked == 1)
        #expect(box.read("target/b") == "2")
    }

    @Test func cancelAtConflictChangesNothing() throws {
        let box = try Sandbox()
        let file = try box.write("source/a", "new")
        try box.write("target/a", "old")
        let result = box.operations.transfer([file], to: box.target, mode: .move, resolve: answer(.cancel))
        #expect(result.cancelled)
        #expect(box.read("source/a") == "new")
        #expect(box.read("target/a") == "old")
    }

    @Test func pasteIntoSameFolder() throws {
        let box = try Sandbox()
        let file = try box.write("source/a.txt", "A")
        _ = box.operations.transfer([file], to: box.source, mode: .copy, resolve: noConflict)
        #expect(box.names(box.source) == ["a (2).txt", "a.txt"])
        let moved = box.operations.transfer([file], to: box.source, mode: .move, resolve: noConflict)
        #expect(moved.failures.isEmpty)
        #expect(box.names(box.source) == ["a (2).txt", "a.txt"])
    }

    @Test(arguments: [TransferMode.copy, .move])
    func folderCannotGoIntoItself(mode: TransferMode) throws {
        let box = try Sandbox()
        try box.write("source/dir/sub/a", "A")
        let dir = box.source.appendingPathComponent("dir")
        let link = box.target.appendingPathComponent("shortcut")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: dir.appendingPathComponent("sub"))

        for destination in [dir, dir.appendingPathComponent("sub"), link] {
            let result = box.operations.transfer([dir], to: destination, mode: mode, resolve: noConflict)
            #expect(result.failures.count == 1)
        }
        #expect(box.names(dir) == ["sub"])
        #expect(box.names(dir.appendingPathComponent("sub")) == ["a"])
    }

    @Test func replacingAParentOfTheSourceKeepsTheSource() throws {
        let box = try Sandbox()
        try box.write("source/x/x/a", "inner")
        let inner = box.source.appendingPathComponent("x/x")
        let result = box.operations.transfer([inner], to: box.source, mode: .move, resolve: answer(.replace))
        #expect(result.failures.isEmpty)
        #expect(box.read("source/x/a") == "inner")
    }
}

@Suite struct BetweenDrivesTests {
    @Test func moveCopiesThenDeletes() throws {
        var box = try Sandbox()
        box.pretendDifferentDrives()
        try box.write("source/dir/a", "A")
        let dir = box.source.appendingPathComponent("dir")
        let result = box.operations.transfer([dir], to: box.target, mode: .move, resolve: noConflict)
        #expect(result.failures.isEmpty)
        #expect(box.read("target/dir/a") == "A")
        #expect(box.names(box.source).isEmpty)
    }

    @Test func failedCopyKeepsSourceAndLeavesNoPartial() throws {
        var box = try Sandbox()
        box.pretendDifferentDrives()
        try box.write("source/dir/a", "A")
        let locked = try box.write("source/dir/b", "B")
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: locked.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: locked.path) }

        let dir = box.source.appendingPathComponent("dir")
        // A plain copy fails on the unreadable file; cloning is not possible for it either.
        let result = box.operations.transfer([dir], to: box.target, mode: .move, resolve: noConflict)
        #expect(result.failures.count == 1)
        #expect(box.names(dir) == ["a", "b"])
        #expect(box.names(box.target).isEmpty)
    }

    @Test func failedReplaceKeepsTheOldFile() throws {
        var box = try Sandbox()
        box.pretendDifferentDrives()
        let file = try box.write("source/a", "new")
        try box.write("target/a", "old")
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: file.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: file.path) }

        let result = box.operations.transfer([file], to: box.target, mode: .move, resolve: answer(.replace))
        #expect(result.failures.count == 1)
        #expect(box.read("target/a") == "old")
        #expect(box.names(box.target) == ["a"])
    }

    @Test func cancelDuringCopyKeepsSource() throws {
        var box = try Sandbox()
        box.pretendDifferentDrives()
        for i in 0..<20 { try box.write("source/dir/f\(i)", "data") }
        let dir = box.source.appendingPathComponent("dir")
        var checks = 0
        let result = box.operations.transfer([dir], to: box.target, mode: .move, resolve: noConflict,
                                             isCancelled: { checks += 1; return checks > 30 })
        #expect(result.cancelled)
        #expect(box.names(dir).count == 20)
        #expect(box.names(box.target).isEmpty)
    }

    @Test func verifyNoticesMissingFile() throws {
        let box = try Sandbox()
        try box.write("source/dir/a", "A")
        try box.write("source/dir/b", "B")
        try box.write("target/dir/a", "A")
        #expect(throws: FileOperationError.self) {
            try FileCopier.verify(box.source.appendingPathComponent("dir"),
                                  matches: box.target.appendingPathComponent("dir"))
        }
    }
}

@Suite struct ActionTests {
    @Test func renameAndUndo() throws {
        let box = try Sandbox()
        let file = try box.write("source/a.txt", "A")
        let result = box.operations.rename(file, to: "b.txt", resolve: noConflict)
        #expect(box.names(box.source) == ["b.txt"])
        _ = box.operations.undo(try #require(result.undo))
        #expect(box.names(box.source) == ["a.txt"])
    }

    @Test func renameOntoExistingAsksFirst() throws {
        let box = try Sandbox()
        let file = try box.write("source/a", "A")
        try box.write("source/b", "B")
        _ = box.operations.rename(file, to: "b", resolve: answer(.skip))
        #expect(box.read("source/a") == "A")
        #expect(box.read("source/b") == "B")
        let result = box.operations.rename(file, to: "b", resolve: answer(.replace))
        #expect(box.read("source/b") == "A")
        _ = box.operations.undo(try #require(result.undo))
        #expect(box.read("source/a") == "A")
        #expect(box.read("source/b") == "B")
    }

    @Test func renameChangingOnlyCapitals() throws {
        let box = try Sandbox()
        let file = try box.write("source/readme", "A")
        let result = box.operations.rename(file, to: "README", resolve: noConflict)
        #expect(box.names(box.source) == ["README"])
        _ = box.operations.undo(try #require(result.undo))
        #expect(box.names(box.source) == ["readme"])
    }

    @Test(arguments: ["", ".", "..", "a/b", "a:b"])
    func invalidNames(name: String) throws {
        let box = try Sandbox()
        let file = try box.write("source/a", "A")
        #expect(box.operations.rename(file, to: name, resolve: noConflict).failures.count == 1)
        #expect(box.names(box.source) == ["a"])
    }

    @Test func trashAndUndo() throws {
        let box = try Sandbox()
        let file = try box.write("source/a", "A")
        let result = box.operations.moveToTrash([file])
        #expect(box.names(box.source).isEmpty)
        _ = box.operations.undo(try #require(result.undo))
        #expect(box.read("source/a") == "A")
    }

    @Test func undoNeverOverwrites() throws {
        let box = try Sandbox()
        let file = try box.write("source/a", "first")
        let result = box.operations.moveToTrash([file])
        try box.write("source/a", "second")
        let undone = box.operations.undo(try #require(result.undo))
        #expect(undone.failures.count == 1)
        #expect(box.read("source/a") == "second")
    }

    @Test func permanentDelete() throws {
        let box = try Sandbox()
        try box.write("source/dir/a", "A")
        let result = box.operations.deletePermanently([box.source.appendingPathComponent("dir")])
        #expect(result.failures.isEmpty)
        #expect(box.names(box.source).isEmpty)
    }

    @Test func newItemsNeverOverwrite() throws {
        let box = try Sandbox()
        for kind in NewItemKind.allCases {
            _ = try box.operations.create(kind, in: box.source)
        }
        _ = try box.operations.create(.text, in: box.source)
        _ = try box.operations.create(.folder, in: box.source)
        #expect(Set(box.names(box.source)) == ["New Folder", "New Folder (2)", "New File", "New File.txt",
                                               "New File (2).txt", "New File.php", "New File.html"])
    }
}
