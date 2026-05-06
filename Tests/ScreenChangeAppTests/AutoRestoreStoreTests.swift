import XCTest
@testable import ScreenChangeApp

final class AutoRestoreStoreTests: XCTestCase {
    func testSetTargetSavesEnabledConfiguration() {
        let defaults = UserDefaults(suiteName: "AutoRestoreStoreTests.set")!
        defaults.removePersistentDomain(forName: "AutoRestoreStoreTests.set")
        let store = UserDefaultsAutoRestoreStore(defaults: defaults)
        let mode = DisplayMode(id: "mode", width: 3840, height: 2160, refreshRate: 60)

        store.setTarget(displayID: "display-1", mode: mode)

        let config = store.configuration(for: "display-1")
        XCTAssertEqual(config?.displayID, "display-1")
        XCTAssertEqual(config?.modeKey, mode.key)
        XCTAssertEqual(config?.isEnabled, true)
    }

    func testToggleOnlyAffectsOneDisplay() {
        let defaults = UserDefaults(suiteName: "AutoRestoreStoreTests.toggle")!
        defaults.removePersistentDomain(forName: "AutoRestoreStoreTests.toggle")
        let store = UserDefaultsAutoRestoreStore(defaults: defaults)
        let mode = DisplayMode(id: "mode", width: 2560, height: 1440, refreshRate: 120)
        store.setTarget(displayID: "display-1", mode: mode)
        store.setTarget(displayID: "display-2", mode: mode)

        store.setEnabled(false, for: "display-1")

        XCTAssertEqual(store.configuration(for: "display-1")?.isEnabled, false)
        XCTAssertEqual(store.configuration(for: "display-2")?.isEnabled, true)
    }

    func testAvailableTargetReturnsMatchingModeOnlyWhenEnabled() {
        let defaults = UserDefaults(suiteName: "AutoRestoreStoreTests.available")!
        defaults.removePersistentDomain(forName: "AutoRestoreStoreTests.available")
        let store = UserDefaultsAutoRestoreStore(defaults: defaults)
        let target = DisplayMode(id: "target", width: 3840, height: 2160, refreshRate: 60)
        let display = DisplayDevice(id: "display-1", name: "4K", currentMode: nil, modes: [target])

        store.setTarget(displayID: "display-1", mode: target)
        XCTAssertEqual(store.availableTarget(for: display), target)

        store.setEnabled(false, for: "display-1")
        XCTAssertNil(store.availableTarget(for: display))
    }

    func testAvailableTargetReturnsNilWhenModeNoLongerExists() {
        let defaults = UserDefaults(suiteName: "AutoRestoreStoreTests.missing")!
        defaults.removePersistentDomain(forName: "AutoRestoreStoreTests.missing")
        let store = UserDefaultsAutoRestoreStore(defaults: defaults)
        let target = DisplayMode(id: "target", width: 3840, height: 2160, refreshRate: 60)
        store.setTarget(displayID: "display-1", mode: target)
        let display = DisplayDevice(id: "display-1", name: "4K", currentMode: nil, modes: [])

        XCTAssertNil(store.availableTarget(for: display))
    }
}
