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
