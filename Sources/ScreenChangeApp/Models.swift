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

struct AutoRestoreMode: Codable, Equatable, Hashable {
    let displayID: String
    let modeKey: ModeKey
    var isEnabled: Bool
    let updatedAt: Date
}
