import Foundation
import Testing
@testable import ExplorerCore

@Suite struct ZipTests {
    let operations = FileOperations()

    private func read(_ url: URL) -> String? { try? String(contentsOf: url, encoding: .utf8) }

    @Test func compressThenExtractKeepsTheOriginal() throws {
        let temp = try TempFolder()
        let file = try temp.file("a.txt", "hello")
        let zip = try #require(operations.compress([file]).created.first)
        #expect(zip.lastPathComponent == "a.txt.zip")
        let extracted = try #require(operations.extract([zip]).created.first)
        #expect(extracted.lastPathComponent != "a.txt")
        #expect(read(extracted) == "hello")
        #expect(read(file) == "hello")
    }

    @Test func severalItemsExtractIntoAFolder() throws {
        let temp = try TempFolder()
        let files = [try temp.file("a.txt", "1"), try temp.file("-b.txt", "2")]
        let zip = try #require(operations.compress(files).created.first)
        #expect(zip.lastPathComponent == "Archive.zip")
        let folder = try #require(operations.extract([zip]).created.first)
        #expect(folder.lastPathComponent == "Archive")
        #expect(read(folder.appendingPathComponent("-b.txt")) == "2")
    }

    @Test func existingZipIsNotOverwritten() throws {
        let temp = try TempFolder()
        let file = try temp.file("a.txt", "x")
        let old = try temp.file("a.txt.zip", "old")
        let result = operations.compress([file])
        #expect(result.created.first != old)
        #expect(read(old) == "old")
    }

    @Test func damagedZipFailsAndLeavesNothing() throws {
        let temp = try TempFolder()
        let bad = try temp.file("bad.zip", "not a zip")
        #expect(operations.extract([bad]).failures.count == 1)
        #expect(try FileManager.default.contentsOfDirectory(atPath: temp.url.path) == ["bad.zip"])
    }
}
