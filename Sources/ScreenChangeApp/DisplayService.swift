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
            return L10n.string("display.builtIn")
        }
        return L10n.format("display.external", String(displayID))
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
