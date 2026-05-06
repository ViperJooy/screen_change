import XCTest
@testable import ScreenChangeApp

final class FavoritesStoreTests: XCTestCase {
    func testAddingFavoritePersistsInUserDefaults() throws {
        let defaults = UserDefaults(suiteName: "FavoritesStoreTests.add")!
        defaults.removePersistentDomain(forName: "FavoritesStoreTests.add")
        let store = UserDefaultsFavoritesStore(defaults: defaults)
        let favorite = FavoriteMode(displayID: "display-1", modeKey: ModeKey(width: 2560, height: 1440, refreshRate: 120))

        store.add(favorite)

        let reloaded = UserDefaultsFavoritesStore(defaults: defaults)
        XCTAssertEqual(reloaded.favorites(for: "display-1"), [favorite])
    }

    func testAddingSameFavoriteTwiceKeepsOneCopy() {
        let defaults = UserDefaults(suiteName: "FavoritesStoreTests.dedupe")!
        defaults.removePersistentDomain(forName: "FavoritesStoreTests.dedupe")
        let store = UserDefaultsFavoritesStore(defaults: defaults)
        let favorite = FavoriteMode(displayID: "display-1", modeKey: ModeKey(width: 1920, height: 1080, refreshRate: 60))

        store.add(favorite)
        store.add(favorite)

        XCTAssertEqual(store.favorites(for: "display-1"), [favorite])
    }

    func testAvailableFavoritesOnlyReturnsModesThatStillExist() {
        let defaults = UserDefaults(suiteName: "FavoritesStoreTests.available")!
        defaults.removePersistentDomain(forName: "FavoritesStoreTests.available")
        let store = UserDefaultsFavoritesStore(defaults: defaults)
        store.add(FavoriteMode(displayID: "display-1", modeKey: ModeKey(width: 2560, height: 1440, refreshRate: 120)))
        store.add(FavoriteMode(displayID: "display-1", modeKey: ModeKey(width: 9999, height: 9999, refreshRate: 10)))
        let availableMode = DisplayMode(id: "available", width: 2560, height: 1440, refreshRate: 120)

        let result = store.availableFavorites(for: DisplayDevice(id: "display-1", name: "Display", currentMode: nil, modes: [availableMode]))

        XCTAssertEqual(result, [availableMode])
    }
}
