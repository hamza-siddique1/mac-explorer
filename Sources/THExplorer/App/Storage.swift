import Foundation
import ExplorerCore

/// Where the app keeps its settings: ~/Library/Application Support/TH Explorer.
enum Storage {
    private static let folder = FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("TH Explorer")

    static let session = JSONStore<SessionState>(file: folder.appendingPathComponent("session.json"))
    static let folderColors = JSONStore<FolderColors>(file: folder.appendingPathComponent("folder-colors.json"))
    static let favorites = JSONStore<Favorites>(file: folder.appendingPathComponent("favorites.json"))
}
