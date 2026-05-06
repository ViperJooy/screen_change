import XCTest
@testable import ScreenChangeApp

@MainActor
final class AppStateAutoRestoreTests: XCTestCase {
    func testSetCurrentAsAutoRestoreStoresCurrentMode() {
        let current = DisplayMode(id: "current", width: 3840, height: 2160, refreshRate: 60)
        let display = DisplayDevice(id: "display-1", name: "4K", currentMode: current, modes: [current])
        let autoRestore = InMemoryAutoRestoreStore()
        let state = AppState(displayService: FakeDisplayService(displays: [display]), favoritesStore: InMemoryFavoritesStore(), autoRestoreStore: autoRestore)
        state.refreshDisplays()

        state.setCurrentAsAutoRestoreMode(for: display)

        XCTAssertEqual(autoRestore.configuration(for: "display-1")?.modeKey, current.key)
        XCTAssertEqual(autoRestore.configuration(for: "display-1")?.isEnabled, true)
    }

    func testPerformAutoRestoreSwitchesOnlyEnabledAvailableTargets() {
        let target = DisplayMode(id: "target", width: 3840, height: 2160, refreshRate: 60)
        let disabled = DisplayMode(id: "disabled", width: 1920, height: 1080, refreshRate: 60)
        let display1 = DisplayDevice(id: "display-1", name: "4K", currentMode: nil, modes: [target])
        let display2 = DisplayDevice(id: "display-2", name: "HD", currentMode: nil, modes: [disabled])
        let service = FakeDisplayService(displays: [display1, display2])
        let autoRestore = InMemoryAutoRestoreStore()
        autoRestore.setTarget(displayID: "display-1", mode: target)
        autoRestore.setTarget(displayID: "display-2", mode: disabled)
        autoRestore.setEnabled(false, for: "display-2")
        let state = AppState(displayService: service, favoritesStore: InMemoryFavoritesStore(), autoRestoreStore: autoRestore)
        state.refreshDisplays()

        state.performAutoRestore()

        XCTAssertEqual(service.switchRequests, [SwitchRequest(displayID: "display-1", mode: target)])
        XCTAssertNil(state.lastError)
    }

    func testPerformAutoRestoreSkipsMissingTargetAndFailedSwitchSilently() {
        let target = DisplayMode(id: "target", width: 3840, height: 2160, refreshRate: 60)
        let display = DisplayDevice(id: "display-1", name: "4K", currentMode: nil, modes: [target])
        let service = FakeDisplayService(displays: [display])
        service.switchResults = [false]
        let autoRestore = InMemoryAutoRestoreStore()
        autoRestore.setTarget(displayID: "display-1", mode: target)
        autoRestore.setTarget(displayID: "missing-display", mode: target)
        let state = AppState(displayService: service, favoritesStore: InMemoryFavoritesStore(), autoRestoreStore: autoRestore)
        state.refreshDisplays()

        state.performAutoRestore()

        XCTAssertEqual(service.switchRequests, [SwitchRequest(displayID: "display-1", mode: target)])
        XCTAssertNil(state.lastError)
    }
}
