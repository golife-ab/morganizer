import AppKit
import XCTest
@testable import MorganizerLib

final class NotchLayoutTests: XCTestCase {
    func testTopAnchorsToScreenFrameMaxYWithoutNudge() {
        let screenFrame = CGRect(x: 0, y: 0, width: 1728, height: 1117)
        let size = NSSize(width: 200, height: 76)
        let geometry = NotchLayout.ScreenGeometry(frame: screenFrame)
        let panel = NotchLayout.frame(for: size, expanded: false, screen: geometry)

        XCTAssertEqual(panel.midX, screenFrame.midX, accuracy: 0.5)
        XCTAssertEqual(panel.maxY, screenFrame.maxY, accuracy: 0.5)
    }

    func testNotchedAndNonNotchedShareTopAnchor() {
        let size = NSSize(width: 180, height: 68)
        let notchedScreen = NotchLayout.ScreenGeometry(
            frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            safeAreaTop: 32,
            auxiliaryTopLeftWidth: 200,
            auxiliaryTopRightWidth: 200
        )
        let plainScreen = NotchLayout.ScreenGeometry(frame: CGRect(x: 0, y: 0, width: 1920, height: 1080))

        let notched = NotchLayout.frame(for: size, expanded: true, screen: notchedScreen)
        let plain = NotchLayout.frame(for: size, expanded: true, screen: plainScreen)

        XCTAssertEqual(notched.maxY, notchedScreen.frame.maxY, accuracy: 0.5)
        XCTAssertEqual(plain.maxY, plainScreen.frame.maxY, accuracy: 0.5)
        XCTAssertEqual(notched.midX, notchedScreen.frame.midX, accuracy: 0.5)
        XCTAssertEqual(plain.midX, plainScreen.frame.midX, accuracy: 0.5)
    }

    func testNotchMetricsFromSafeAreaAndAuxiliaryAreas() {
        let geometry = NotchLayout.ScreenGeometry(
            frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            safeAreaTop: 32,
            auxiliaryTopLeftWidth: 210,
            auxiliaryTopRightWidth: 210
        )
        XCTAssertEqual(geometry.notchHeight, 32)
        XCTAssertEqual(geometry.notchWidth, 1512 - 210 - 210)
        XCTAssertTrue(geometry.isNotchedDisplay)
    }

    func testNotchWidthFallbackWhenAuxiliaryMissing() {
        let geometry = NotchLayout.ScreenGeometry(
            frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            safeAreaTop: 32
        )
        XCTAssertEqual(geometry.notchWidth, NotchLayout.notchWidthFallback)
    }

    func testNonNotchWidthZeroAndCompactPanelSize() {
        let geometry = NotchLayout.ScreenGeometry(frame: CGRect(x: 0, y: 0, width: 1920, height: 1080))
        XCTAssertEqual(geometry.notchWidth, 0)
        XCTAssertEqual(geometry.notchHeight, 0)
        let compact = NotchLayout.compactPanelSize(for: geometry)
        XCTAssertEqual(compact.width, NotchLayout.nonNotchCompactWidth)
        XCTAssertEqual(compact.height, NotchLayout.compactMinBodyHeight)
    }

    func testNotchedCompactPanelIncludesWings() {
        let geometry = NotchLayout.ScreenGeometry(
            frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            safeAreaTop: 32,
            auxiliaryTopLeftWidth: 200,
            auxiliaryTopRightWidth: 200
        )
        let compact = NotchLayout.compactPanelSize(for: geometry)
        XCTAssertEqual(compact.width, geometry.notchWidth + 2 * NotchLayout.wingWidth)
        XCTAssertEqual(compact.height, 34)
    }

    func testMetricsUsesMainScreenFrameWhenAvailable() throws {
        guard let screen = NSScreen.main else {
            throw XCTSkip("No main screen in test host")
        }
        let geometry = NotchLayout.ScreenGeometry(screen: screen)
        let size = NotchLayout.compactPanelSize(for: geometry)
        let panel = NotchLayout.metrics(for: size, expanded: false, screen: screen)
        XCTAssertEqual(panel.midX, screen.frame.midX, accuracy: 1)
        XCTAssertEqual(panel.maxY, screen.frame.maxY, accuracy: 1)
    }
}