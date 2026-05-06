# Auto Restore Display Mode Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add per-display Auto Restore so the app restores a chosen resolution/refresh-rate on launch and when displays reconnect.

**Architecture:** Store Auto Restore settings separately from favorites in `UserDefaults`. Add restore orchestration to `AppState`, expose controls in `MenuController`, and use a small AppKit/CoreGraphics observer plus cancellable `Task` delay in `AppDelegate`.

**Tech Stack:** Swift 6, SwiftPM, AppKit, Quartz Display Services, UserDefaults, XCTest.

---

## File Structure

- `Sources/ScreenChangeApp/Models.swift` — add `AutoRestoreMode` model.
- `Sources/ScreenChangeApp/AutoRestoreStore.swift` — create `AutoRestoreStoring` and `UserDefaultsAutoRestoreStore`.
- `Sources/ScreenChangeApp/AppState.swift` — inject auto restore store and add restore operations.
- `Sources/ScreenChangeApp/MenuController.swift` — add per-display menu items.
- `Sources/ScreenChangeApp/DisplayReconfigurationObserver.swift` — create display-change observer wrapper.
- `Sources/ScreenChangeApp/AppDelegate.swift` — schedule launch and display-change restores.
- `Tests/ScreenChangeAppTests/AutoRestoreStoreTests.swift` — store tests.
- `Tests/ScreenChangeAppTests/AppStateAutoRestoreTests.swift` — restore behavior tests.

---

### Task 1: Add Auto Restore model and store

**Files:**
- Modify: `Sources/ScreenChangeApp/Models.swift`
- Create: `Sources/ScreenChangeApp/AutoRestoreStore.swift`
- Test: `Tests/ScreenChangeAppTests/AutoRestoreStoreTests.swift`

- [ ] **Step 1: Write failing store tests**

Create `Tests/ScreenChangeAppTests/AutoRestoreStoreTests.swift`:

```swift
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
```

- [ ] **Step 2: Run test to verify it fails**

Run: `swift test --filter AutoRestoreStoreTests`

Expected: FAIL because `UserDefaultsAutoRestoreStore` and `AutoRestoreMode` do not exist.

- [ ] **Step 3: Add model**

Append to `Sources/ScreenChangeApp/Models.swift`:

```swift
struct AutoRestoreMode: Codable, Equatable, Hashable {
    let displayID: String
    let modeKey: ModeKey
    var isEnabled: Bool
    let updatedAt: Date
}
```

- [ ] **Step 4: Implement store**

Create `Sources/ScreenChangeApp/AutoRestoreStore.swift`:

```swift
import Foundation

protocol AutoRestoreStoring: AnyObject {
    func allConfigurations() -> [AutoRestoreMode]
    func configuration(for displayID: String) -> AutoRestoreMode?
    func setTarget(displayID: String, mode: DisplayMode)
    func setEnabled(_ isEnabled: Bool, for displayID: String)
    func availableTarget(for display: DisplayDevice) -> DisplayMode?
}

final class UserDefaultsAutoRestoreStore: AutoRestoreStoring {
    private let defaults: UserDefaults
    private let key = "autoRestoreModes"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func allConfigurations() -> [AutoRestoreMode] {
        guard let data = defaults.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([AutoRestoreMode].self, from: data)) ?? []
    }

    func configuration(for displayID: String) -> AutoRestoreMode? {
        allConfigurations().first { $0.displayID == displayID }
    }

    func setTarget(displayID: String, mode: DisplayMode) {
        upsert(AutoRestoreMode(displayID: displayID, modeKey: mode.key, isEnabled: true, updatedAt: Date()))
    }

    func setEnabled(_ isEnabled: Bool, for displayID: String) {
        guard var config = configuration(for: displayID) else { return }
        config.isEnabled = isEnabled
        upsert(config)
    }

    func availableTarget(for display: DisplayDevice) -> DisplayMode? {
        guard let config = configuration(for: display.id), config.isEnabled else { return nil }
        return display.modes.first { config.modeKey.matches($0) }
    }

    private func upsert(_ config: AutoRestoreMode) {
        var configs = allConfigurations().filter { $0.displayID != config.displayID }
        configs.append(config)
        save(configs)
    }

    private func save(_ configs: [AutoRestoreMode]) {
        let data = try? JSONEncoder().encode(configs)
        defaults.set(data, forKey: key)
    }
}
```

- [ ] **Step 5: Run store tests**

Run: `swift test --filter AutoRestoreStoreTests`

Expected: PASS.

---

### Task 2: Add AppState auto restore behavior

**Files:**
- Modify: `Sources/ScreenChangeApp/AppState.swift`
- Test: `Tests/ScreenChangeAppTests/AppStateAutoRestoreTests.swift`
- Modify tests that instantiate `AppState` to pass `autoRestoreStore`.

- [ ] **Step 1: Write failing AppState tests**

Create `Tests/ScreenChangeAppTests/AppStateAutoRestoreTests.swift`:

```swift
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
```

- [ ] **Step 2: Run test to verify it fails**

Run: `swift test --filter AppStateAutoRestoreTests`

Expected: FAIL because `AppState` initializer and methods are missing.

- [ ] **Step 3: Update existing AppState test helpers**

Move duplicated `FakeDisplayService`, `SwitchRequest`, and `InMemoryFavoritesStore` from `AppStateTests.swift` into package-visible test helper file `Tests/ScreenChangeAppTests/TestDoubles.swift`, and add `InMemoryAutoRestoreStore`:

```swift
import Foundation
@testable import ScreenChangeApp

struct SwitchRequest: Equatable {
    let displayID: String
    let mode: DisplayMode
}

final class FakeDisplayService: DisplayServicing {
    var stubDisplays: [DisplayDevice]
    var switchResults: [Bool] = []
    var switchRequests: [SwitchRequest] = []

    init(displays: [DisplayDevice] = []) {
        self.stubDisplays = displays
    }

    func displays() -> [DisplayDevice] {
        stubDisplays
    }

    func setMode(_ mode: DisplayMode, for displayID: String) -> Bool {
        switchRequests.append(SwitchRequest(displayID: displayID, mode: mode))
        if switchResults.isEmpty { return true }
        return switchResults.removeFirst()
    }
}

final class InMemoryFavoritesStore: FavoritesStoring {
    private var values: [FavoriteMode] = []

    func allFavorites() -> [FavoriteMode] { values }
    func favorites(for displayID: String) -> [FavoriteMode] { values.filter { $0.displayID == displayID } }
    func availableFavorites(for display: DisplayDevice) -> [DisplayMode] {
        values.compactMap { favorite in display.modes.first { favorite.matches(displayID: display.id, mode: $0) } }
    }
    func add(_ favorite: FavoriteMode) {
        if !values.contains(favorite) { values.append(favorite) }
    }
}

final class InMemoryAutoRestoreStore: AutoRestoreStoring {
    private var values: [AutoRestoreMode] = []

    func allConfigurations() -> [AutoRestoreMode] { values }
    func configuration(for displayID: String) -> AutoRestoreMode? { values.first { $0.displayID == displayID } }
    func setTarget(displayID: String, mode: DisplayMode) {
        upsert(AutoRestoreMode(displayID: displayID, modeKey: mode.key, isEnabled: true, updatedAt: Date()))
    }
    func setEnabled(_ isEnabled: Bool, for displayID: String) {
        guard var config = configuration(for: displayID) else { return }
        config.isEnabled = isEnabled
        upsert(config)
    }
    func availableTarget(for display: DisplayDevice) -> DisplayMode? {
        guard let config = configuration(for: display.id), config.isEnabled else { return nil }
        return display.modes.first { config.modeKey.matches($0) }
    }
    private func upsert(_ config: AutoRestoreMode) {
        values.removeAll { $0.displayID == config.displayID }
        values.append(config)
    }
}
```

- [ ] **Step 4: Implement AppState behavior**

Replace `AppState` initializer and add methods:

```swift
@MainActor
final class AppState {
    private let displayService: DisplayServicing
    let favoritesStore: FavoritesStoring
    let autoRestoreStore: AutoRestoreStoring

    private(set) var displays: [DisplayDevice] = []
    private(set) var lastError: String?

    init(displayService: DisplayServicing, favoritesStore: FavoritesStoring, autoRestoreStore: AutoRestoreStoring) {
        self.displayService = displayService
        self.favoritesStore = favoritesStore
        self.autoRestoreStore = autoRestoreStore
    }

    // keep existing refreshDisplays, switchMode, favoriteCurrentMode, clearError

    func setCurrentAsAutoRestoreMode(for display: DisplayDevice) {
        guard let currentMode = display.currentMode else { return }
        autoRestoreStore.setTarget(displayID: display.id, mode: currentMode)
    }

    func setAutoRestoreEnabled(_ isEnabled: Bool, for display: DisplayDevice) {
        autoRestoreStore.setEnabled(isEnabled, for: display.id)
    }

    func performAutoRestore() {
        for display in displays {
            guard let target = autoRestoreStore.availableTarget(for: display) else { continue }
            _ = displayService.setMode(target, for: display.id)
        }
        refreshDisplays()
    }
}
```

- [ ] **Step 5: Run AppState auto restore tests**

Run: `swift test --filter AppStateAutoRestoreTests`

Expected: PASS.

- [ ] **Step 6: Run full tests**

Run: `swift test`

Expected: PASS.

---

### Task 3: Add menu controls

**Files:**
- Modify: `Sources/ScreenChangeApp/MenuController.swift`
- Modify: `Sources/ScreenChangeApp/AppDelegate.swift`

- [ ] **Step 1: Add menu items**

In `MenuController.displayMenuItem(for:)`, after `Favorite Current Mode`, add:

```swift
        let setAutoRestore = NSMenuItem(title: "Set Current as Auto Restore Mode", action: #selector(setCurrentAsAutoRestoreMode(_:)), keyEquivalent: "")
        setAutoRestore.target = self
        setAutoRestore.representedObject = display.id
        setAutoRestore.isEnabled = display.currentMode != nil
        submenu.addItem(setAutoRestore)

        let autoRestore = NSMenuItem(title: "Auto Restore", action: #selector(toggleAutoRestore(_:)), keyEquivalent: "")
        autoRestore.target = self
        autoRestore.representedObject = display.id
        if let config = state.autoRestoreStore.configuration(for: display.id) {
            autoRestore.isEnabled = true
            autoRestore.state = config.isEnabled ? .on : .off
        } else {
            autoRestore.isEnabled = false
        }
        submenu.addItem(autoRestore)
```

- [ ] **Step 2: Add actions**

Add to `MenuController`:

```swift
    @objc private func setCurrentAsAutoRestoreMode(_ sender: NSMenuItem) {
        guard let displayID = sender.representedObject as? String,
              let display = state.displays.first(where: { $0.id == displayID }) else {
            return
        }
        state.setCurrentAsAutoRestoreMode(for: display)
        rebuildMenu()
    }

    @objc private func toggleAutoRestore(_ sender: NSMenuItem) {
        guard let displayID = sender.representedObject as? String,
              let display = state.displays.first(where: { $0.id == displayID }),
              let config = state.autoRestoreStore.configuration(for: display.id) else {
            return
        }
        state.setAutoRestoreEnabled(!config.isEnabled, for: display)
        rebuildMenu()
    }
```

- [ ] **Step 3: Wire store in AppDelegate**

Update `AppDelegate` state creation:

```swift
        let state = AppState(
            displayService: QuartzDisplayService(),
            favoritesStore: UserDefaultsFavoritesStore(),
            autoRestoreStore: UserDefaultsAutoRestoreStore()
        )
```

- [ ] **Step 4: Build**

Run: `swift build`

Expected: PASS.

---

### Task 4: Add display reconfiguration observer and delayed restore scheduling

**Files:**
- Create: `Sources/ScreenChangeApp/DisplayReconfigurationObserver.swift`
- Modify: `Sources/ScreenChangeApp/AppDelegate.swift`

- [ ] **Step 1: Implement observer**

Create `Sources/ScreenChangeApp/DisplayReconfigurationObserver.swift`:

```swift
import ApplicationServices
import Foundation

@MainActor
final class DisplayReconfigurationObserver {
    private let onChange: @MainActor () -> Void

    init(onChange: @escaping @MainActor () -> Void) {
        self.onChange = onChange
        let pointer = Unmanaged.passUnretained(self).toOpaque()
        CGDisplayRegisterReconfigurationCallback(Self.callback, pointer)
    }

    deinit {
        let pointer = Unmanaged.passUnretained(self).toOpaque()
        CGDisplayRemoveReconfigurationCallback(Self.callback, pointer)
    }

    private static let callback: CGDisplayReconfigurationCallBack = { _, flags, userInfo in
        guard flags.contains(.addFlag) || flags.contains(.removeFlag) || flags.contains(.setModeFlag),
              let userInfo else {
            return
        }
        let observer = Unmanaged<DisplayReconfigurationObserver>.fromOpaque(userInfo).takeUnretainedValue()
        Task { @MainActor in
            observer.onChange()
        }
    }
}
```

- [ ] **Step 2: Schedule restores in AppDelegate**

Replace `AppDelegate` with:

```swift
import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var menuController: MenuController?
    private var state: AppState?
    private var displayObserver: DisplayReconfigurationObserver?
    private var autoRestoreTask: Task<Void, Never>?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        let state = AppState(
            displayService: QuartzDisplayService(),
            favoritesStore: UserDefaultsFavoritesStore(),
            autoRestoreStore: UserDefaultsAutoRestoreStore()
        )
        state.refreshDisplays()
        self.state = state

        menuController = MenuController(
            state: state,
            launchAtLoginService: LaunchAtLoginService()
        )

        displayObserver = DisplayReconfigurationObserver { [weak self] in
            self?.handleDisplayConfigurationChanged()
        }
        scheduleAutoRestore()
    }

    func applicationWillTerminate(_ notification: Notification) {
        autoRestoreTask?.cancel()
    }

    private func handleDisplayConfigurationChanged() {
        state?.refreshDisplays()
        menuController?.rebuildMenu()
        scheduleAutoRestore()
    }

    private func scheduleAutoRestore() {
        autoRestoreTask?.cancel()
        autoRestoreTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                self?.state?.refreshDisplays()
                self?.state?.performAutoRestore()
                self?.menuController?.rebuildMenu()
            }
        }
    }
}
```

- [ ] **Step 3: Build**

Run: `swift build`

Expected: PASS.

---

### Task 5: Final verification and bundle rebuild

**Files:**
- Existing build script: `scripts/build-app.sh`

- [ ] **Step 1: Run full tests**

Run: `swift test`

Expected: PASS with all tests including Auto Restore tests.

- [ ] **Step 2: Build release app bundle**

Run: `scripts/build-app.sh`

Expected: PASS and prints `.build/release/ScreenChange.app`.

- [ ] **Step 3: Manual verification**

Run: `open .build/release/ScreenChange.app`

Verify:

```text
[ ] Each display menu has Set Current as Auto Restore Mode.
[ ] Auto Restore is disabled until a target is set.
[ ] Setting current mode enables Auto Restore for that display.
[ ] Relaunching the app restores the display after about 3 seconds.
[ ] Reconnecting an external display restores it after about 3 seconds.
[ ] Disabling Auto Restore stops relaunch/reconnect restoration.
[ ] Manual switching and Favorites still work.
```

---

## Self-Review

Spec coverage:

- Per-display target mode: Task 1 and Task 3.
- Per-display enabled switch: Task 1 and Task 3.
- Launch restore: Task 4.
- Display change restore: Task 4.
- 3-second delay and cancellation: Task 4.
- Missing target and failed switch silently skipped: Task 2.
- Separate from favorites: Task 1 uses separate store; Task 2 injects both stores.
- Tests for store and AppState restore: Tasks 1 and 2.

Placeholder scan: no placeholders remain; each step has concrete files, code, commands, and expected results.

Type consistency: `AutoRestoreMode`, `AutoRestoreStoring`, `UserDefaultsAutoRestoreStore`, `availableTarget(for:)`, `performAutoRestore()`, and menu action names are consistent across tasks.
