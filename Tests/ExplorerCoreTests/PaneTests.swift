import Foundation
import Testing
@testable import ExplorerCore

@Suite struct PaneSetTests {
    @Test func startsWithOnePaneAndNoOther() {
        let panes = PaneSet()
        #expect(panes.count == 1)
        #expect(panes.other == nil)
    }

    @Test(arguments: [(PaneLayout.single, 1), (.sideBySide, 2), (.stacked, 2), (.grid, 4)])
    func layoutsHaveTheRightNumberOfPanes(layout: PaneLayout, count: Int) {
        var panes = PaneSet()
        panes.setLayout(layout)
        #expect(panes.count == count)
        #expect(panes.active == 0)
    }

    @Test func otherPaneIsTheLastUsedOne() {
        var panes = PaneSet()
        panes.setLayout(.grid)
        panes.activate(2)
        panes.activate(3)
        #expect(panes.other == 2)
        panes.activate(2)
        #expect(panes.other == 3)
    }

    @Test func shrinkingKeepsTheMostRecentlyUsedPanes() {
        var panes = PaneSet()
        panes.setLayout(.grid)
        panes.activate(1)
        panes.activate(3)
        let kept = panes.setLayout(.sideBySide)
        #expect(kept == [1, 3])
        #expect(panes.active == 1)
        #expect(panes.other == 0)
    }

    @Test func closingPanesAdjustsTheLayout() {
        var panes = PaneSet()
        panes.setLayout(.grid)
        panes.activate(2)
        panes.activate(1)
        let first = panes.close(1)
        #expect(first)
        #expect(panes.count == 3)
        #expect(panes.layout == .grid)
        #expect(panes.active == 1) // was pane 2
        panes.close(1)
        #expect(panes.layout == .sideBySide)
        panes.close(0)
        #expect(panes.layout == .single)
        let last = panes.close(0)
        #expect(!last)
    }

    @Test func cyclingWraps() {
        var panes = PaneSet()
        panes.setLayout(.grid)
        panes.cycle(by: -1)
        #expect(panes.active == 3)
        panes.cycle(by: 1)
        #expect(panes.active == 0)
    }
}

@Suite struct DropTests {
    let temp: URL
    let source: URL
    let folder: URL
    let target: URL

    init() throws {
        temp = FileManager.default.temporaryDirectory.appendingPathComponent("th-drop-\(UUID().uuidString)")
        source = temp.appendingPathComponent("file.txt")
        folder = temp.appendingPathComponent("folder")
        target = temp.appendingPathComponent("target")
        for url in [folder.appendingPathComponent("inner"), target] {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }
        try Data("x".utf8).write(to: source)
    }

    private func operations(sameDrive: Bool) -> FileOperations {
        var operations = FileOperations()
        operations.isSameVolume = { _, _ in sameDrive }
        return operations
    }

    @Test func movesOnTheSameDrive() {
        #expect(operations(sameDrive: true).dropMode(for: [source], to: target, forceCopy: false) == .move)
    }

    @Test func copiesBetweenDrives() {
        #expect(operations(sameDrive: false).dropMode(for: [source], to: target, forceCopy: false) == .copy)
    }

    @Test func optionForcesACopy() {
        #expect(operations(sameDrive: true).dropMode(for: [source], to: target, forceCopy: true) == .copy)
    }

    @Test func folderCannotBeDroppedIntoItself() {
        for destination in [folder, folder.appendingPathComponent("inner")] {
            for copy in [true, false] {
                #expect(operations(sameDrive: true).dropMode(for: [folder], to: destination, forceCopy: copy) == nil)
            }
        }
    }

    @Test func movingToTheSameFolderIsIgnoredButOptionDuplicates() {
        #expect(operations(sameDrive: true).dropMode(for: [source], to: temp, forceCopy: false) == nil)
        #expect(operations(sameDrive: true).dropMode(for: [source], to: temp, forceCopy: true) == .copy)
    }
}
