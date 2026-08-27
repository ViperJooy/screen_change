import AppKit

@MainActor
final class MenuController: NSObject {
    private let statusItem: NSStatusItem
    private let state: AppState
    private let launchAtLoginService: LaunchAtLoginServicing

    init(state: AppState, launchAtLoginService: LaunchAtLoginServicing) {
        self.state = state
        self.launchAtLoginService = launchAtLoginService
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()
        if let button = statusItem.button {
            button.image = StatusIconProvider.makeStatusIcon()
            button.imagePosition = .imageOnly
        }
        rebuildMenu()
    }

    func rebuildMenu() {
        let menu = NSMenu(title: L10n.string("menu.title"))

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
            let emptyItem = NSMenuItem(title: L10n.string("menu.noDisplays"), action: nil, keyEquivalent: "")
            emptyItem.isEnabled = false
            menu.addItem(emptyItem)
        }

        menu.addItem(.separator())
        menu.addItem(actionItem(title: L10n.string("menu.refreshDisplays"), action: #selector(refreshDisplays)))

        let launchItem = actionItem(title: L10n.string("menu.launchAtLogin"), action: #selector(toggleLaunchAtLogin))
        launchItem.state = launchAtLoginService.isEnabled ? .on : .off
        menu.addItem(launchItem)

        menu.addItem(.separator())
        let privacyItem = NSMenuItem(title: L10n.string("menu.privacyPolicy"), action: #selector(openPrivacyPolicy), keyEquivalent: "")
        privacyItem.target = self
        privacyItem.isEnabled = PrivacyPolicyLink.isAvailable
        menu.addItem(privacyItem)

        menu.addItem(.separator())
        menu.addItem(actionItem(title: L10n.string("menu.quit"), action: #selector(quit)))

        statusItem.menu = menu
    }

    private func displayMenuItem(for display: DisplayDevice) -> NSMenuItem {
        let item = NSMenuItem(title: display.name, action: nil, keyEquivalent: "")
        let submenu = NSMenu(title: display.name)

        let currentTitle = display.currentMode.map { L10n.format("menu.currentMode", $0.fullTitle) }
            ?? L10n.string("menu.currentModeUnknown")
        let currentItem = NSMenuItem(title: currentTitle, action: nil, keyEquivalent: "")
        currentItem.isEnabled = false
        submenu.addItem(currentItem)

        let favoriteModes = state.favoritesStore.availableFavorites(for: display)
        if !favoriteModes.isEmpty {
            submenu.addItem(.separator())
            let favoritesItem = NSMenuItem(title: L10n.string("menu.favorites"), action: nil, keyEquivalent: "")
            let favoritesMenu = NSMenu(title: L10n.string("menu.favorites"))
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
        let favoriteCurrent = NSMenuItem(title: L10n.string("menu.favoriteCurrentMode"), action: #selector(favoriteCurrentMode(_:)), keyEquivalent: "")
        favoriteCurrent.target = self
        favoriteCurrent.representedObject = display.id
        favoriteCurrent.isEnabled = display.currentMode != nil
        submenu.addItem(favoriteCurrent)

        let setAutoRestore = NSMenuItem(title: L10n.string("menu.setAutoRestoreMode"), action: #selector(setCurrentAsAutoRestoreMode(_:)), keyEquivalent: "")
        setAutoRestore.target = self
        setAutoRestore.representedObject = display.id
        setAutoRestore.isEnabled = display.currentMode != nil
        submenu.addItem(setAutoRestore)

        let autoRestore = NSMenuItem(title: L10n.string("menu.autoRestore"), action: #selector(toggleAutoRestore(_:)), keyEquivalent: "")
        autoRestore.target = self
        autoRestore.representedObject = display.id
        if let config = state.autoRestoreStore.configuration(for: display.id) {
            autoRestore.isEnabled = true
            autoRestore.state = config.isEnabled ? .on : .off
        } else {
            autoRestore.isEnabled = false
        }
        submenu.addItem(autoRestore)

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

    @objc private func openPrivacyPolicy() {
        PrivacyPolicyLink.open()
    }
}

private struct ModeSelection {
    let displayID: String
    let mode: DisplayMode
}
