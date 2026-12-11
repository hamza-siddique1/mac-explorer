import Foundation
import Testing
@testable import ExplorerCore

private func item(_ name: String, folder: Bool = false, size: Int64? = nil, day: Double = 0) -> FileItem {
    FileItem(url: URL(fileURLWithPath: "/x/\(name)"), name: name, isFolder: folder,
             size: size, modified: Date(timeIntervalSince1970: day * 86400))
}

@Suite struct SortingTests {
    let items = [item("b.txt", size: 10, day: 1), item("Zeta", folder: true),
                 item("a10.txt", size: 5, day: 3), item("a2.txt", size: 20, day: 2),
                 item("alpha", folder: true)]

    @Test func foldersAndFilesMixInNaturalNameOrder() {
        let names = FileSort(key: .name, ascending: true).sorted(items).map(\.name)
        #expect(names == ["a2.txt", "a10.txt", "alpha", "b.txt", "Zeta"])
    }

    @Test func newestFirstByDefault() {
        #expect(FileSort().sorted(items).map(\.name) == ["a10.txt", "a2.txt", "b.txt", "Zeta", "alpha"])
    }

    @Test func bySizeAndDate() {
        #expect(FileSort(key: .size, ascending: true).sorted(items).suffix(3).map(\.name) == ["a10.txt", "b.txt", "a2.txt"])
        #expect(FileSort(key: .modified, ascending: true).sorted(items).suffix(3).map(\.name) == ["b.txt", "a2.txt", "a10.txt"])
    }
}

@Suite struct FormattingTests {
    @Test func dateIsDayMonthYear() {
        let utc = TimeZone(identifier: "UTC")!
        #expect(Formatting.date(Date(timeIntervalSince1970: 0), timeZone: utc) == "01.01.1970")
        #expect(Formatting.date(nil) == "")
    }

    @Test func sizes() {
        #expect(Formatting.size(nil) == "")
        #expect(Formatting.size(512) == "512 B")
        #expect(Formatting.size(1536) == "1.5 KB")
        #expect(Formatting.size(20 * 1024 * 1024) == "20 MB")
    }
}

@Suite struct HistoryTests {
    @Test func backForwardUp() {
        var history = NavigationHistory(URL(fileURLWithPath: "/a/b"))
        #expect(!history.canGoBack)
        history.visit(URL(fileURLWithPath: "/a/b/c"))
        let wentBack = history.goBack()
        #expect(wentBack)
        #expect(history.current.path == "/a/b")
        let wentForward = history.goForward()
        #expect(wentForward)
        #expect(history.current.path == "/a/b/c")
        let wentUp = history.goUp()
        #expect(wentUp)
        #expect(history.current.path == "/a/b")
    }

    @Test func newVisitClearsForward() {
        var history = NavigationHistory(URL(fileURLWithPath: "/a"))
        history.visit(URL(fileURLWithPath: "/b"))
        history.goBack()
        history.visit(URL(fileURLWithPath: "/c"))
        #expect(!history.canGoForward)
    }

    @Test func cannotGoAboveRoot() {
        var history = NavigationHistory(URL(fileURLWithPath: "/"))
        let wentUp = history.goUp()
        #expect(!wentUp)
    }
}

@Suite struct DirectoryTests {
    @Test func listsWithExtensionsAndHiddenToggle() throws {
        let temp = try TempFolder()
        try temp.file("note.txt", "hello")
        try temp.file(".secret")
        try temp.folder("sub")

        let visible = try DirectoryLoader.load(temp.url, includeHidden: false)
        #expect(Set(visible.map(\.name)) == ["note.txt", "sub"])
        #expect(visible.first { $0.name == "note.txt" }?.size == 5)
        #expect(visible.first { $0.name == "sub" }?.isFolder == true)
        #expect(try DirectoryLoader.load(temp.url, includeHidden: true).count == 3)
    }

    @Test func packagesAreFilesAndFolderLinksAreFolders() throws {
        let temp = try TempFolder()
        try temp.folder("Fake.app")
        let target = try temp.folder("target")
        try FileManager.default.createSymbolicLink(
            at: temp.url.appendingPathComponent("link"), withDestinationURL: target)

        let items = try DirectoryLoader.load(temp.url, includeHidden: false)
        #expect(items.first { $0.name == "Fake.app" }?.isFolder == false)
        #expect(items.first { $0.name == "link" }?.isFolder == true)
    }

    @Test func tenThousandItems() throws {
        let temp = try TempFolder()
        for i in 0..<10_000 { try temp.file("file\(i).txt") }
        let start = Date()
        let items = FileSort().sorted(try DirectoryLoader.load(temp.url, includeHidden: false))
        let seconds = Date().timeIntervalSince(start)
        print("Loaded and sorted 10,000 items in \(seconds)s")
        #expect(items.count == 10_000)
        #expect(seconds < 5)
    }

    @Test func addressBarInput() throws {
        let temp = try TempFolder()
        try temp.folder("sub")
        try temp.file("a.txt")
        guard case .folder(let folder) = PathInput.resolve("sub", relativeTo: temp.url) else {
            Issue.record("expected a folder"); return
        }
        #expect(folder.lastPathComponent == "sub")
        guard case .file = PathInput.resolve(temp.url.path + "/a.txt", relativeTo: temp.url) else {
            Issue.record("expected a file"); return
        }
        #expect(PathInput.resolve("nope", relativeTo: temp.url) == .notFound)
    }

    @Test func breadcrumbs() {
        let paths = PathInput.breadcrumbs(for: URL(fileURLWithPath: "/Users/me/Docs")).map(\.path)
        #expect(paths == ["/", "/Users", "/Users/me", "/Users/me/Docs"])
    }

    @MainActor @Test func watcherNoticesNewFile() async throws {
        let temp = try TempFolder()
        var changes = 0
        let watcher = FolderWatcher(folder: temp.url) { changes += 1 }
        try await Task.sleep(for: .milliseconds(500))
        try temp.file("new.txt")
        for _ in 0..<50 where changes == 0 { try await Task.sleep(for: .milliseconds(100)) }
        #expect(changes > 0)
        withExtendedLifetime(watcher) {}
    }
}
