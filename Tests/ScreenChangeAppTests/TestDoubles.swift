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

    func favorites(for displayID: String) -> [FavoriteMode] {
        values.filter { $0.displayID == displayID }
    }

    func availableFavorites(for display: DisplayDevice) -> [DisplayMode] {
        values.compactMap { favorite in
            display.modes.first { favorite.matches(displayID: display.id, mode: $0) }
        }
    }

    func add(_ favorite: FavoriteMode) {
        if !values.contains(favorite) { values.append(favorite) }
    }
}

final class InMemoryAutoRestoreStore: AutoRestoreStoring {
    private var values: [AutoRestoreMode] = []

    func allConfigurations() -> [AutoRestoreMode] { values }

    func configuration(for displayID: String) -> AutoRestoreMode? {
        values.first { $0.displayID == displayID }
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
        values.removeAll { $0.displayID == config.displayID }
        values.append(config)
    }
}
