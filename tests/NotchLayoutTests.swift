import AppKit
import XCTest
@testable import MorganizerLib

final class NotchLayoutTests: XCTestCase {
    func testTopAnchorsToScreenFrameMaxY() {
        let screenFrame = CGRect(x: 0, y: 0, width: 1728, height: 1117)
        let size = NSSize(width: 200, height: 76)
        let geometry = NotchLayout.ScreenGeometry(frame: screenFrame)
        let panel = NotchLayout.frame(for: size, expanded: false, screen: geometry)

        XCTAssertEqual(panel.midX, screenFrame.midX, accuracy: 0.5)
        XCTAssertEqual(panel.maxY, screenFrame.maxY - 4, accuracy: 0.5)
    }

    func testNotchedAndNonNotchedShareTopAnchor() {
        let size = NSSize(width: 180, height: 68)
        let notchedScreen = NotchLayout.ScreenGeometry(frame: CGRect(x: 0, y: 0, width: 1512, height: 982))
        let plainScreen = NotchLayout.ScreenGeometry(frame: CGRect(x: 0, y: 0, width: 1920, height: 1080))

        let notched = NotchLayout.frame(for: size, expanded: true, screen: notchedScreen)
        let plain = NotchLayout.frame(for: size, expanded: true, screen: plainScreen)

        XCTAssertEqual(notched.maxY, notchedScreen.frame.maxY, accuracy: 0.5)
        XCTAssertEqual(plain.maxY, plainScreen.frame.maxY, accuracy: 0.5)
        XCTAssertEqual(notched.midX, notchedScreen.frame.midX, accuracy: 0.5)
        XCTAssertEqual(plain.midX, plainScreen.frame.midX, accuracy: 0.5)
    }

    func testMetricsUsesMainScreenFrameWhenAvailable() throws {
        guard let screen = NSScreen.main else {
            throw XCTSkip("No main screen in test host")
        }
        let size = NSSize(width: 200, height: 76)
        let panel = NotchLayout.metrics(for: size, expanded: false, screen: screen)
        XCTAssertEqual(panel.midX, screen.frame.midX, accuracy: 1)
        XCTAssertEqual(panel.maxY, screen.frame.maxY - 4, accuracy: 1)
    }
}