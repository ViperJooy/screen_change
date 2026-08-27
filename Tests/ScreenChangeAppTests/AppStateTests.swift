import XCTest
@testable import ScreenChangeApp

@MainActor
final class AppStateTests: XCTestCase {
    func testRefreshLoadsDisplays() {
        let service = FakeDisplayService()
        service.stubDisplays = [DisplayDevice(id: "display-1", name: "Display", currentMode: nil, modes: [])]
        let state = AppState(displayService: service, favoritesStore: InMemoryFavoritesStore())

        state.refreshDisplays()

        XCTAssertEqual(state.displays.map(\.id), ["display-1"])
    }

    func testFavoriteCurrentModeStoresCurrentMode() {
        let current = DisplayMode(id: "current", width: 2560, height: 1440, refreshRate: 120)
        let display = DisplayDevice(id: "display-1", name: "Display", currentMode: current, modes: [current])
        let favorites = InMemoryFavoritesStore()
        let state = AppState(displayService: FakeDisplayService(displays: [display]), favoritesStore: favorites)
        state.refreshDisplays()

        state.favoriteCurrentMode(for: display)

        XCTAssertEqual(favorites.allFavorites(), [FavoriteMode(displayID: "display-1", modeKey: current.key)])
    }

    func testFailedSwitchAttemptsRecoveryAndSetsError() {
        let original = DisplayMode(id: "original", width: 1920, height: 1080, refreshRate: 60)
        let target = DisplayMode(id: "target", width: 2560, height: 1440, refreshRate: 120)
        let display = DisplayDevice(id: "display-1", name: "Display", currentMode: original, modes: [original, target])
        let service = FakeDisplayService(displays: [display])
        service.switchResults = [false, true]
        let state = AppState(displayService: service, favoritesStore: InMemoryFavoritesStore())
        state.refreshDisplays()

        state.switchMode(target, for: display)

        XCTAssertEqual(service.switchRequests, [
            SwitchRequest(displayID: "display-1", mode: target),
            SwitchRequest(displayID: "display-1", mode: original)
        ])
        XCTAssertEqual(state.lastError, L10n.string("error.switchFailedAndRestored"))
    }
}
