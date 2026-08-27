import Foundation

@MainActor
final class AppState {
    private let displayService: DisplayServicing
    let favoritesStore: FavoritesStoring
    let autoRestoreStore: AutoRestoreStoring

    private(set) var displays: [DisplayDevice] = []
    private(set) var lastError: String?

    init(displayService: DisplayServicing, favoritesStore: FavoritesStoring, autoRestoreStore: AutoRestoreStoring = UserDefaultsAutoRestoreStore()) {
        self.displayService = displayService
        self.favoritesStore = favoritesStore
        self.autoRestoreStore = autoRestoreStore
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
            lastError = L10n.string("error.switchFailedAndRestored")
        } else {
            lastError = L10n.string("error.switchFailed")
        }
        refreshDisplays()
    }

    func favoriteCurrentMode(for display: DisplayDevice) {
        guard let currentMode = display.currentMode else { return }
        favoritesStore.add(FavoriteMode(displayID: display.id, modeKey: currentMode.key))
    }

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

    func clearError() {
        lastError = nil
    }
}
