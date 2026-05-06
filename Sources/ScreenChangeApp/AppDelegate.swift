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
