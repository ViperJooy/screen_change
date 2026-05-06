import AppKit
import XCTest
@testable import ScreenChangeApp

final class StatusIconProviderTests: XCTestCase {
    func testStatusIconLoadsFromBundledSVG() {
        let image = StatusIconProvider.makeStatusIcon()

        XCTAssertNotNil(image)
        XCTAssertEqual(image?.size, NSSize(width: 18, height: 18))
        XCTAssertTrue(image?.isTemplate == false)
    }
}
