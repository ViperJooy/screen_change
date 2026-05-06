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
