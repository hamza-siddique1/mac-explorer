import Foundation
import Testing
@testable import ExplorerCore

@Suite struct FolderColorsTests {
    private func url(_ path: String) -> URL { URL(fileURLWithPath: path) }

    @Test func setAndClear() {
        var colors = FolderColors()
        colors.set(.red, for: url("/a/work"))
        #expect(colors.color(of: url("/a/work")) == .red)
        colors.set(nil, for: url("/a/work"))
        #expect(colors == FolderColors())
    }

    @Test func followsRenameIncludingSubfolders() {
        var colors = FolderColors()
        colors.set(.red, for: url("/a/work"))
        colors.set(.green, for: url("/a/work/done"))
        colors.set(.pink, for: url("/a/workshop"))
        colors.move(from: url("/a/work"), to: url("/b/job"))
        #expect(colors.color(of: url("/b/job")) == .red)
        #expect(colors.color(of: url("/b/job/done")) == .green)
        #expect(colors.color(of: url("/a/work")) == nil)
        #expect(colors.color(of: url("/a/workshop")) == .pink)
    }

    @Test func removeForgetsSubfolders() {
        var colors = FolderColors()
        colors.set(.red, for: url("/a/work"))
        colors.set(.green, for: url("/a/work/done"))
        colors.remove(url("/a/work"))
        #expect(colors == FolderColors())
    }

    @Test func survivesSaving() throws {
        var colors = FolderColors()
        colors.set(.teal, for: url("/a"))
        let data = try JSONEncoder().encode(colors)
        #expect(try JSONDecoder().decode(FolderColors.self, from: data) == colors)
    }
}
