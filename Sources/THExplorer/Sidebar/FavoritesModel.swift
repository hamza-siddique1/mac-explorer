import Foundation
import ExplorerCore

/// The shared favourites list; changes are saved at once.
final class FavoritesModel {
    static let shared = FavoritesModel()
    static let changed = Notification.Name("FavoritesChanged")

    private(set) var favorites = Storage.favorites.load()
        ?? Favorites.standard(home: FileManager.default.homeDirectoryForCurrentUser)

    func add(_ url: URL) { update { $0.add(url) } }
    func remove(_ url: URL) { update { $0.remove(url) } }

    private func update(_ change: (inout Favorites) -> Void) {
        change(&favorites)
        try? Storage.favorites.save(favorites)
        NotificationCenter.default.post(name: Self.changed, object: nil)
    }
}
