import Foundation

protocol FavoritesStoring: AnyObject {
    func allFavorites() -> [FavoriteMode]
    func favorites(for displayID: String) -> [FavoriteMode]
    func availableFavorites(for display: DisplayDevice) -> [DisplayMode]
    func add(_ favorite: FavoriteMode)
}

final class UserDefaultsFavoritesStore: FavoritesStoring {
    private let defaults: UserDefaults
    private let key = "favoriteModes"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func allFavorites() -> [FavoriteMode] {
        guard let data = defaults.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([FavoriteMode].self, from: data)) ?? []
    }

    func favorites(for displayID: String) -> [FavoriteMode] {
        allFavorites().filter { $0.displayID == displayID }
    }

    func availableFavorites(for display: DisplayDevice) -> [DisplayMode] {
        favorites(for: display.id).compactMap { favorite in
            display.modes.first { mode in
                favorite.matches(displayID: display.id, mode: mode)
            }
        }
    }

    func add(_ favorite: FavoriteMode) {
        var favorites = allFavorites()
        guard !favorites.contains(favorite) else { return }
        favorites.append(favorite)
        save(favorites)
    }

    private func save(_ favorites: [FavoriteMode]) {
        let data = try? JSONEncoder().encode(favorites)
        defaults.set(data, forKey: key)
    }
}
