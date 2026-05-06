# Mac Display Mode Menu Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a macOS 15+ native menu bar app that exposes more system display mode combinations than System Settings and lets users switch resolution/refresh-rate quickly.

**Architecture:** Start with a Swift Package executable so the app can be built and tested quickly without Xcode project setup. Keep display enumeration/switching behind `DisplayServicing`, persistence behind `FavoritesStoring`, login item handling behind `LaunchAtLoginServicing`, and build the live menu with `NSStatusItem`/`NSMenu`.

**Tech Stack:** Swift 6, Swift Package Manager, SwiftUI app entry, AppKit menus, Quartz Display Services, ServiceManagement, UserDefaults, XCTest.

---

## File Structure

- `Package.swift` — SwiftPM package definition for executable and tests.
- `Sources/ScreenChangeApp/ScreenChangeApp.swift` — SwiftUI `@main` entry point and AppKit app delegate bridge.
- `Sources/ScreenChangeApp/AppDelegate.swift` — creates services, `AppState`, and `MenuController`.
- `Sources/ScreenChangeApp/Models.swift` — focused domain models: display, mode, favorite, mode key.
- `Sources/ScreenChangeApp/DisplayService.swift` — protocol plus Quartz implementation for enumerating and switching display modes.
- `Sources/ScreenChangeApp/FavoritesStore.swift` — `UserDefaults` persistence for local favorites.
- `Sources/ScreenChangeApp/LaunchAtLoginService.swift` — ServiceManagement wrapper for login item toggle.
- `Sources/ScreenChangeApp/AppState.swift` — app coordination: refresh, favorite current mode, switch mode with recovery.
- `Sources/ScreenChangeApp/MenuController.swift` — `NSStatusItem` and dynamic menu construction.
- `Tests/ScreenChangeAppTests/ModelTests.swift` — grouping, formatting, matching tests.
- `Tests/ScreenChangeAppTests/FavoritesStoreTests.swift` — local favorite persistence tests.
- `Tests/ScreenChangeAppTests/AppStateTests.swift` — refresh, favorite, switching failure recovery tests.

---

### Task 1: Scaffold Swift package and app entry

**Files:**
- Create: `Package.swift`
- Create: `Sources/ScreenChangeApp/ScreenChangeApp.swift`
- Create: `Sources/ScreenChangeApp/AppDelegate.swift`

- [ ] **Step 1: Create SwiftPM package file**

Create `Package.swift`:

```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ScreenChange",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .executable(name: "ScreenChange", targets: ["ScreenChangeApp"])
    ],
    targets: [
        .executableTarget(
            name: "ScreenChangeApp",
            path: "Sources/ScreenChangeApp",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("SwiftUI")
            ]
        ),
        .testTarget(
            name: "ScreenChangeAppTests",
            dependencies: ["ScreenChangeApp"],
            path: "Tests/ScreenChangeAppTests"
        )
    ]
)
```

- [ ] **Step 2: Create app entry**

Create `Sources/ScreenChangeApp/ScreenChangeApp.swift`:

```swift
import SwiftUI

@main
struct ScreenChangeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
```

- [ ] **Step 3: Create minimal app delegate**

Create `Sources/ScreenChangeApp/AppDelegate.swift`:

```swift
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }
}
```

- [ ] **Step 4: Build package**

Run:

```bash
swift build
```

Expected: build succeeds and creates `.build/debug/ScreenChange`.

- [ ] **Step 5: Commit if this directory is a git repository**

Run:

```bash
git status --short && git add Package.swift Sources/ScreenChangeApp/ScreenChangeApp.swift Sources/ScreenChangeApp/AppDelegate.swift && git commit -m "feat: scaffold menu bar app"
```

Expected in a git repository: commit succeeds. Expected in the current non-git directory: `git status` fails with `not a git repository`; continue without committing.

---

### Task 2: Add domain models and formatting behavior

**Files:**
- Create: `Sources/ScreenChangeApp/Models.swift`
- Create: `Tests/ScreenChangeAppTests/ModelTests.swift`

- [ ] **Step 1: Write model tests first**

Create `Tests/ScreenChangeAppTests/ModelTests.swift`:

```swift
import XCTest
@testable import ScreenChangeApp

final class ModelTests: XCTestCase {
    func testModeTitleFormatsResolutionOnly() {
        let mode = DisplayMode(id: "a", width: 2560, height: 1440, refreshRate: 120)
        XCTAssertEqual(mode.resolutionTitle, "2560×1440")
        XCTAssertEqual(mode.refreshRateTitle, "120Hz")
        XCTAssertEqual(mode.fullTitle, "120Hz · 2560×1440")
    }

    func testFractionalRefreshRateFormatsOneDecimalPlace() {
        let mode = DisplayMode(id: "b", width: 1920, height: 1080, refreshRate: 59.94)
        XCTAssertEqual(mode.refreshRateTitle, "59.9Hz")
    }

    func testModesGroupByRefreshRateDescendingThenResolutionDescending() {
        let modes = [
            DisplayMode(id: "60-small", width: 1920, height: 1080, refreshRate: 60),
            DisplayMode(id: "120-large", width: 3024, height: 1964, refreshRate: 120),
            DisplayMode(id: "120-small", width: 2560, height: 1440, refreshRate: 120)
        ]

        let groups = DisplayMode.groupsByRefreshRate(modes)

        XCTAssertEqual(groups.map(\.title), ["120Hz", "60Hz"])
        XCTAssertEqual(groups[0].modes.map(\.resolutionTitle), ["3024×1964", "2560×1440"])
        XCTAssertEqual(groups[1].modes.map(\.resolutionTitle), ["1920×1080"])
    }

    func testFavoriteMatchesEquivalentMode() {
        let favorite = FavoriteMode(displayID: "display-1", modeKey: ModeKey(width: 2560, height: 1440, refreshRate: 120))
        let mode = DisplayMode(id: "different-low-level-id", width: 2560, height: 1440, refreshRate: 120.0)

        XCTAssertTrue(favorite.matches(displayID: "display-1", mode: mode))
        XCTAssertFalse(favorite.matches(displayID: "display-2", mode: mode))
    }
}
```

- [ ] **Step 2: Run tests and verify failure**

Run:

```bash
swift test --filter ModelTests
```

Expected: FAIL because `DisplayMode`, `ModeKey`, and `FavoriteMode` are not defined.

- [ ] **Step 3: Implement models**

Create `Sources/ScreenChangeApp/Models.swift`:

```swift
import Foundation

struct DisplayDevice: Identifiable, Equatable {
    let id: String
    let name: String
    var currentMode: DisplayMode?
    var modes: [DisplayMode]
}

struct DisplayMode: Identifiable, Codable, Equatable, Hashable {
    let id: String
    let width: Int
    let height: Int
    let refreshRate: Double

    var key: ModeKey {
        ModeKey(width: width, height: height, refreshRate: refreshRate)
    }

    var resolutionTitle: String {
        "\(width)×\(height)"
    }

    var refreshRateTitle: String {
        let rounded = refreshRate.rounded()
        if abs(refreshRate - rounded) < 0.05 {
            return "\(Int(rounded))Hz"
        }
        return String(format: "%.1fHz", refreshRate)
    }

    var fullTitle: String {
        "\(refreshRateTitle) · \(resolutionTitle)"
    }

    static func groupsByRefreshRate(_ modes: [DisplayMode]) -> [RefreshRateGroup] {
        let grouped = Dictionary(grouping: modes) { mode in
            mode.refreshRateTitle
        }

        return grouped.map { title, modes in
            RefreshRateGroup(
                title: title,
                refreshRate: modes.first?.refreshRate ?? 0,
                modes: modes.sorted { left, right in
                    if left.width == right.width {
                        return left.height > right.height
                    }
                    return left.width > right.width
                }
            )
        }
        .sorted { left, right in
            left.refreshRate > right.refreshRate
        }
    }
}

struct RefreshRateGroup: Equatable {
    let title: String
    let refreshRate: Double
    let modes: [DisplayMode]
}

struct ModeKey: Codable, Equatable, Hashable {
    let width: Int
    let height: Int
    let refreshRate: Double

    func matches(_ mode: DisplayMode) -> Bool {
        width == mode.width && height == mode.height && abs(refreshRate - mode.refreshRate) < 0.05
    }
}

struct FavoriteMode: Codable, Equatable, Hashable {
    let displayID: String
    let modeKey: ModeKey

    func matches(displayID: String, mode: DisplayMode) -> Bool {
        self.displayID == displayID && modeKey.matches(mode)
    }
}
```

- [ ] **Step 4: Run model tests**

Run:

```bash
swift test --filter ModelTests
```

Expected: PASS.

- [ ] **Step 5: Commit if possible**

Run:

```bash
git status --short && git add Sources/ScreenChangeApp/Models.swift Tests/ScreenChangeAppTests/ModelTests.swift && git commit -m "feat: add display mode models"
```

Expected in a git repository: commit succeeds. Expected in the current non-git directory: `git status` fails; continue.

---

### Task 3: Add favorites persistence

**Files:**
- Create: `Sources/ScreenChangeApp/FavoritesStore.swift`
- Create: `Tests/ScreenChangeAppTests/FavoritesStoreTests.swift`

- [ ] **Step 1: Write persistence tests first**

Create `Tests/ScreenChangeAppTests/FavoritesStoreTests.swift`:

```swift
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
```

- [ ] **Step 2: Run tests and verify failure**

Run:

```bash
swift test --filter FavoritesStoreTests
```

Expected: FAIL because `UserDefaultsFavoritesStore` is not defined.

- [ ] **Step 3: Implement favorites store**

Create `Sources/ScreenChangeApp/FavoritesStore.swift`:

```swift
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
```

- [ ] **Step 4: Run favorites tests**

Run:

```bash
swift test --filter FavoritesStoreTests
```

Expected: PASS.

- [ ] **Step 5: Commit if possible**

Run:

```bash
git status --short && git add Sources/ScreenChangeApp/FavoritesStore.swift Tests/ScreenChangeAppTests/FavoritesStoreTests.swift && git commit -m "feat: persist favorite display modes"
```

Expected in a git repository: commit succeeds. Expected in the current non-git directory: `git status` fails; continue.

---

### Task 4: Add display service protocol, fake, and Quartz implementation

**Files:**
- Create: `Sources/ScreenChangeApp/DisplayService.swift`

- [ ] **Step 1: Create display service abstraction and Quartz implementation**

Create `Sources/ScreenChangeApp/DisplayService.swift`:

```swift
import ApplicationServices
import Foundation

protocol DisplayServicing: AnyObject {
    func displays() -> [DisplayDevice]
    func setMode(_ mode: DisplayMode, for displayID: String) -> Bool
}

final class QuartzDisplayService: DisplayServicing {
    func displays() -> [DisplayDevice] {
        var count: UInt32 = 0
        CGGetOnlineDisplayList(0, nil, &count)
        guard count > 0 else { return [] }

        var ids = Array(repeating: CGDirectDisplayID(), count: Int(count))
        let result = CGGetOnlineDisplayList(count, &ids, &count)
        guard result == .success else { return [] }

        return ids.compactMap { displayID in
            let modes = availableModes(for: displayID)
            let currentMode = currentMode(for: displayID)
            return DisplayDevice(
                id: String(displayID),
                name: displayName(for: displayID),
                currentMode: currentMode,
                modes: modes
            )
        }
    }

    func setMode(_ mode: DisplayMode, for displayID: String) -> Bool {
        guard let directDisplayID = CGDirectDisplayID(displayID),
              let cgMode = cgMode(matching: mode, displayID: directDisplayID) else {
            return false
        }

        return CGDisplaySetDisplayMode(directDisplayID, cgMode, nil) == .success
    }

    private func availableModes(for displayID: CGDirectDisplayID) -> [DisplayMode] {
        let options = [kCGDisplayShowDuplicateLowResolutionModes as String: true] as CFDictionary
        guard let cgModes = CGDisplayCopyAllDisplayModes(displayID, options) as? [CGDisplayMode] else {
            return []
        }

        var seen = Set<ModeKey>()
        return cgModes.compactMap { cgMode in
            let refreshRate = normalizedRefreshRate(cgMode.refreshRate)
            guard refreshRate > 0 else { return nil }
            let mode = DisplayMode(
                id: modeID(cgMode),
                width: cgMode.width,
                height: cgMode.height,
                refreshRate: refreshRate
            )
            guard seen.insert(mode.key).inserted else { return nil }
            return mode
        }
    }

    private func currentMode(for displayID: CGDirectDisplayID) -> DisplayMode? {
        guard let cgMode = CGDisplayCopyDisplayMode(displayID) else { return nil }
        let refreshRate = normalizedRefreshRate(cgMode.refreshRate)
        return DisplayMode(id: modeID(cgMode), width: cgMode.width, height: cgMode.height, refreshRate: refreshRate)
    }

    private func cgMode(matching mode: DisplayMode, displayID: CGDirectDisplayID) -> CGDisplayMode? {
        let options = [kCGDisplayShowDuplicateLowResolutionModes as String: true] as CFDictionary
        guard let cgModes = CGDisplayCopyAllDisplayModes(displayID, options) as? [CGDisplayMode] else {
            return nil
        }

        return cgModes.first { candidate in
            candidate.width == mode.width &&
            candidate.height == mode.height &&
            abs(normalizedRefreshRate(candidate.refreshRate) - mode.refreshRate) < 0.05
        }
    }

    private func displayName(for displayID: CGDirectDisplayID) -> String {
        if CGDisplayIsBuiltin(displayID) != 0 {
            return "Built-in Display"
        }
        return "Display \(displayID)"
    }

    private func normalizedRefreshRate(_ refreshRate: Double) -> Double {
        if refreshRate > 0 {
            return refreshRate
        }
        return 60
    }

    private func modeID(_ mode: CGDisplayMode) -> String {
        "\(mode.width)x\(mode.height)@\(normalizedRefreshRate(mode.refreshRate))"
    }
}
```

- [ ] **Step 2: Build package**

Run:

```bash
swift build
```

Expected: PASS.

- [ ] **Step 3: Commit if possible**

Run:

```bash
git status --short && git add Sources/ScreenChangeApp/DisplayService.swift && git commit -m "feat: enumerate quartz display modes"
```

Expected in a git repository: commit succeeds. Expected in the current non-git directory: `git status` fails; continue.

---

### Task 5: Add app state coordination with failure recovery

**Files:**
- Create: `Sources/ScreenChangeApp/AppState.swift`
- Create: `Tests/ScreenChangeAppTests/AppStateTests.swift`

- [ ] **Step 1: Write app state tests first**

Create `Tests/ScreenChangeAppTests/AppStateTests.swift`:

```swift
import XCTest
@testable import ScreenChangeApp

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
        XCTAssertEqual(state.lastError, "切换失败，已恢复")
    }
}

private struct SwitchRequest: Equatable {
    let displayID: String
    let mode: DisplayMode
}

private final class FakeDisplayService: DisplayServicing {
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

private final class InMemoryFavoritesStore: FavoritesStoring {
    private var values: [FavoriteMode] = []

    func allFavorites() -> [FavoriteMode] {
        values
    }

    func favorites(for displayID: String) -> [FavoriteMode] {
        values.filter { $0.displayID == displayID }
    }

    func availableFavorites(for display: DisplayDevice) -> [DisplayMode] {
        values.compactMap { favorite in
            display.modes.first { favorite.matches(displayID: display.id, mode: $0) }
        }
    }

    func add(_ favorite: FavoriteMode) {
        if !values.contains(favorite) {
            values.append(favorite)
        }
    }
}
```

- [ ] **Step 2: Run tests and verify failure**

Run:

```bash
swift test --filter AppStateTests
```

Expected: FAIL because `AppState` is not defined.

- [ ] **Step 3: Implement AppState**

Create `Sources/ScreenChangeApp/AppState.swift`:

```swift
import Foundation

@MainActor
final class AppState {
    private let displayService: DisplayServicing
    let favoritesStore: FavoritesStoring

    private(set) var displays: [DisplayDevice] = []
    private(set) var lastError: String?

    init(displayService: DisplayServicing, favoritesStore: FavoritesStoring) {
        self.displayService = displayService
        self.favoritesStore = favoritesStore
    }

    func refreshDisplays() {
        displays = displayService.displays()
    }

    func switchMode(_ mode: DisplayMode, for display: DisplayDevice) {
        lastError = nil
        let previousMode = display.currentMode
        let didSwitch = displayService.setMode(mode, for: display.id)

        if didSwitch {
            refreshDisplays()
            return
        }

        if let previousMode {
            _ = displayService.setMode(previousMode, for: display.id)
            lastError = "切换失败，已恢复"
        } else {
            lastError = "切换失败"
        }
        refreshDisplays()
    }

    func favoriteCurrentMode(for display: DisplayDevice) {
        guard let currentMode = display.currentMode else { return }
        favoritesStore.add(FavoriteMode(displayID: display.id, modeKey: currentMode.key))
    }

    func clearError() {
        lastError = nil
    }
}
```

- [ ] **Step 4: Run app state tests**

Run:

```bash
swift test --filter AppStateTests
```

Expected: PASS.

- [ ] **Step 5: Run full test suite**

Run:

```bash
swift test
```

Expected: PASS.

- [ ] **Step 6: Commit if possible**

Run:

```bash
git status --short && git add Sources/ScreenChangeApp/AppState.swift Tests/ScreenChangeAppTests/AppStateTests.swift && git commit -m "feat: coordinate display switching state"
```

Expected in a git repository: commit succeeds. Expected in the current non-git directory: `git status` fails; continue.

---

### Task 6: Add launch-at-login service

**Files:**
- Create: `Sources/ScreenChangeApp/LaunchAtLoginService.swift`

- [ ] **Step 1: Implement launch-at-login wrapper**

Create `Sources/ScreenChangeApp/LaunchAtLoginService.swift`:

```swift
import Foundation
import ServiceManagement

protocol LaunchAtLoginServicing: AnyObject {
    var isEnabled: Bool { get }
    func setEnabled(_ enabled: Bool)
}

final class LaunchAtLoginService: LaunchAtLoginServicing {
    var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("Launch at login change failed: \(error.localizedDescription)")
        }
    }
}
```

- [ ] **Step 2: Build package**

Run:

```bash
swift build
```

Expected: PASS.

- [ ] **Step 3: Commit if possible**

Run:

```bash
git status --short && git add Sources/ScreenChangeApp/LaunchAtLoginService.swift && git commit -m "feat: add launch at login service"
```

Expected in a git repository: commit succeeds. Expected in the current non-git directory: `git status` fails; continue.

---

### Task 7: Build menu controller and wire services

**Files:**
- Create: `Sources/ScreenChangeApp/MenuController.swift`
- Modify: `Sources/ScreenChangeApp/AppDelegate.swift`

- [ ] **Step 1: Implement dynamic menu controller**

Create `Sources/ScreenChangeApp/MenuController.swift`:

```swift
import AppKit

@MainActor
final class MenuController: NSObject {
    private let statusItem: NSStatusItem
    private let state: AppState
    private let launchAtLoginService: LaunchAtLoginServicing

    init(state: AppState, launchAtLoginService: LaunchAtLoginServicing) {
        self.state = state
        self.launchAtLoginService = launchAtLoginService
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        statusItem.button?.title = "Display"
        rebuildMenu()
    }

    func rebuildMenu() {
        let menu = NSMenu(title: "Screen Change")

        if let error = state.lastError {
            let errorItem = NSMenuItem(title: error, action: nil, keyEquivalent: "")
            errorItem.isEnabled = false
            menu.addItem(errorItem)
            menu.addItem(.separator())
            state.clearError()
        }

        for display in state.displays {
            menu.addItem(displayMenuItem(for: display))
        }

        if state.displays.isEmpty {
            let emptyItem = NSMenuItem(title: "No Displays Found", action: nil, keyEquivalent: "")
            emptyItem.isEnabled = false
            menu.addItem(emptyItem)
        }

        menu.addItem(.separator())
        menu.addItem(actionItem(title: "Refresh Displays", action: #selector(refreshDisplays)))

        let launchItem = actionItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin))
        launchItem.state = launchAtLoginService.isEnabled ? .on : .off
        menu.addItem(launchItem)

        menu.addItem(.separator())
        menu.addItem(actionItem(title: "Quit", action: #selector(quit)))

        statusItem.menu = menu
    }

    private func displayMenuItem(for display: DisplayDevice) -> NSMenuItem {
        let item = NSMenuItem(title: display.name, action: nil, keyEquivalent: "")
        let submenu = NSMenu(title: display.name)

        let currentTitle = display.currentMode.map { "Current: \($0.fullTitle)" } ?? "Current: Unknown"
        let currentItem = NSMenuItem(title: currentTitle, action: nil, keyEquivalent: "")
        currentItem.isEnabled = false
        submenu.addItem(currentItem)

        let favoriteModes = state.favoritesStore.availableFavorites(for: display)
        if !favoriteModes.isEmpty {
            submenu.addItem(.separator())
            let favoritesItem = NSMenuItem(title: "Favorites", action: nil, keyEquivalent: "")
            let favoritesMenu = NSMenu(title: "Favorites")
            for mode in favoriteModes {
                favoritesMenu.addItem(modeMenuItem(mode: mode, display: display, title: mode.fullTitle))
            }
            favoritesItem.submenu = favoritesMenu
            submenu.addItem(favoritesItem)
        }

        submenu.addItem(.separator())
        for group in DisplayMode.groupsByRefreshRate(display.modes) {
            let groupItem = NSMenuItem(title: group.title, action: nil, keyEquivalent: "")
            let groupMenu = NSMenu(title: group.title)
            for mode in group.modes {
                groupMenu.addItem(modeMenuItem(mode: mode, display: display, title: mode.resolutionTitle))
            }
            groupItem.submenu = groupMenu
            submenu.addItem(groupItem)
        }

        submenu.addItem(.separator())
        let favoriteCurrent = NSMenuItem(title: "Favorite Current Mode", action: #selector(favoriteCurrentMode(_:)), keyEquivalent: "")
        favoriteCurrent.target = self
        favoriteCurrent.representedObject = display.id
        favoriteCurrent.isEnabled = display.currentMode != nil
        submenu.addItem(favoriteCurrent)

        item.submenu = submenu
        return item
    }

    private func modeMenuItem(mode: DisplayMode, display: DisplayDevice, title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: #selector(selectMode(_:)), keyEquivalent: "")
        item.target = self
        item.representedObject = ModeSelection(displayID: display.id, mode: mode)
        if display.currentMode?.key == mode.key {
            item.state = .on
        }
        return item
    }

    private func actionItem(title: String, action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    @objc private func selectMode(_ sender: NSMenuItem) {
        guard let selection = sender.representedObject as? ModeSelection,
              let display = state.displays.first(where: { $0.id == selection.displayID }) else {
            return
        }
        state.switchMode(selection.mode, for: display)
        rebuildMenu()
    }

    @objc private func favoriteCurrentMode(_ sender: NSMenuItem) {
        guard let displayID = sender.representedObject as? String,
              let display = state.displays.first(where: { $0.id == displayID }) else {
            return
        }
        state.favoriteCurrentMode(for: display)
        rebuildMenu()
    }

    @objc private func refreshDisplays() {
        state.refreshDisplays()
        rebuildMenu()
    }

    @objc private func toggleLaunchAtLogin() {
        launchAtLoginService.setEnabled(!launchAtLoginService.isEnabled)
        rebuildMenu()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}

private struct ModeSelection {
    let displayID: String
    let mode: DisplayMode
}
```

- [ ] **Step 2: Wire services in app delegate**

Replace `Sources/ScreenChangeApp/AppDelegate.swift` with:

```swift
import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var menuController: MenuController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        let state = AppState(
            displayService: QuartzDisplayService(),
            favoritesStore: UserDefaultsFavoritesStore()
        )
        state.refreshDisplays()

        menuController = MenuController(
            state: state,
            launchAtLoginService: LaunchAtLoginService()
        )
    }
}
```

- [ ] **Step 3: Build package**

Run:

```bash
swift build
```

Expected: PASS.

- [ ] **Step 4: Run app manually**

Run:

```bash
swift run ScreenChange
```

Expected: a menu bar item titled `Display` appears; clicking it shows connected displays, refresh-rate submenus, resolution items, `Refresh Displays`, `Launch at Login`, and `Quit`.

- [ ] **Step 5: Commit if possible**

Run:

```bash
git status --short && git add Sources/ScreenChangeApp/MenuController.swift Sources/ScreenChangeApp/AppDelegate.swift && git commit -m "feat: build display mode menu"
```

Expected in a git repository: commit succeeds. Expected in the current non-git directory: `git status` fails; continue.

---

### Task 8: Final verification and minimal app bundle script

**Files:**
- Create: `scripts/build-app.sh`

- [ ] **Step 1: Create bundle build script**

Create `scripts/build-app.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

swift build -c release

APP_DIR=".build/release/ScreenChange.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR"
cp ".build/release/ScreenChange" "$MACOS_DIR/ScreenChange"
cat > "$CONTENTS_DIR/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>ScreenChange</string>
    <key>CFBundleIdentifier</key>
    <string>local.screenchange.app</string>
    <key>CFBundleName</key>
    <string>ScreenChange</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>15.0</string>
    <key>LSUIElement</key>
    <true/>
</dict>
</plist>
PLIST

echo "$APP_DIR"
```

- [ ] **Step 2: Make script executable**

Run:

```bash
chmod +x scripts/build-app.sh
```

Expected: command succeeds.

- [ ] **Step 3: Run all automated tests**

Run:

```bash
swift test
```

Expected: PASS.

- [ ] **Step 4: Build release app bundle**

Run:

```bash
scripts/build-app.sh
```

Expected: PASS and prints `.build/release/ScreenChange.app`.

- [ ] **Step 5: Launch the bundled app**

Run:

```bash
open .build/release/ScreenChange.app
```

Expected: the app appears only in the menu bar, not in the Dock.

- [ ] **Step 6: Manual verification checklist**

Verify on macOS 15+:

```text
[ ] Menu bar item appears.
[ ] All connected displays appear as top-level display menu items.
[ ] Each display lists refresh-rate groups before resolution items.
[ ] Current mode has a checkmark.
[ ] Clicking a different mode switches that display.
[ ] Favorite Current Mode adds the current mode to Favorites.
[ ] Quitting and reopening preserves favorites.
[ ] Refresh Displays rebuilds the display list after plug/unplug.
[ ] Launch at Login toggles without crashing.
[ ] A failed switch does not crash the app and shows a one-time error item.
```

- [ ] **Step 7: Commit if possible**

Run:

```bash
git status --short && git add scripts/build-app.sh && git commit -m "chore: add app bundle build script"
```

Expected in a git repository: commit succeeds. Expected in the current non-git directory: `git status` fails; continue.

---

## Self-Review

Spec coverage:

- macOS 15+ native menu bar app: Task 1 and Task 8.
- Swift + SwiftUI + AppKit + Quartz Display Services: Tasks 1, 4, and 7.
- Enumerate all connected displays: Task 4.
- Display grouping by display → refresh rate → resolution: Tasks 2 and 7.
- Immediate mode switching: Tasks 4, 5, and 7.
- Current mode marker: Tasks 2 and 7.
- Favorite current mode with local persistence: Tasks 3, 5, and 7.
- Launch at login toggle: Tasks 6 and 7.
- Refresh displays menu action: Task 7.
- Failure recovery: Task 5.
- No main window / menu-bar-only behavior: Tasks 1 and 8.

Placeholder scan: no incomplete placeholders are present; every task has explicit files, code, commands, and expected results.

Type consistency: `DisplayMode`, `ModeKey`, `FavoriteMode`, `DisplayDevice`, `DisplayServicing`, `FavoritesStoring`, `LaunchAtLoginServicing`, `AppState`, and `MenuController` names are consistent across tasks.
