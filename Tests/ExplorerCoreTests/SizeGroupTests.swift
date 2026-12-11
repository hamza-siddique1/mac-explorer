import Foundation
import Testing
@testable import ExplorerCore

@Suite struct SizeGroupTests {
    private func item(_ size: Int64?, folder: Bool = false) -> FileItem {
        FileItem(url: URL(fileURLWithPath: "/x"), name: "x", isFolder: folder,
                 isHidden: false, size: size, modified: nil, type: "")
    }

    @Test func groupsBySize() {
        #expect(SizeGroup.title(for: item(nil, folder: true)) == "Folders")
        #expect(SizeGroup.title(for: item(999)) == "From 100 bytes to 1 KB")
        #expect(SizeGroup.title(for: item(1_000)) == "From 1 KB to 10 KB")
        #expect(SizeGroup.title(for: item(5_000_000_000)) == "Over 1 GB")
    }

    @Test func headingOnlyWhereAGroupStarts() {
        let items = [item(nil, folder: true), item(200), item(300), item(2_000)]
        #expect(items.indices.map { SizeGroup.heading(at: $0, in: items) }
                == ["Folders", "From 100 bytes to 1 KB", nil, "From 1 KB to 10 KB"])
    }
}
