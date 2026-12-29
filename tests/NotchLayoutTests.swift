import AppKit
import SwiftUI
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

    func testNonNotchWidthZeroAndForcedNotchCompactPanelSize() {
        let geometry = NotchLayout.ScreenGeometry(frame: CGRect(x: 0, y: 0, width: 1920, height: 1080))
        XCTAssertEqual(geometry.notchWidth, 0)
        XCTAssertEqual(geometry.notchHeight, 0)
        XCTAssertFalse(geometry.hasPhysicalNotch)
        let compact = NotchLayout.compactPanelSize(for: geometry, chrome: .notch)
        XCTAssertEqual(compact.width, NotchLayout.notchWidthFallback)
        XCTAssertEqual(compact.height, geometry.menuBarHeight)
        XCTAssertEqual(compact.height, NotchLayout.fallbackMenuBarHeight)
        XCTAssertLessThanOrEqual(compact.height, geometry.menuBarHeight)
    }

    func testNotchedIdleVisualMatchesHardwareNotch() {
        let geometry = notchedGeometry(height: 32)
        let visual = NotchLayout.compactVisualSize(for: geometry, liveActivity: false)
        XCTAssertEqual(visual.width, geometry.notchWidth)
        XCTAssertEqual(visual.height, geometry.notchHeight)
        XCTAssertEqual(NotchLayout.compactBodyHeight(for: geometry), geometry.notchHeight)
    }

    func testExpandedHubKeepsSameContentHeightBelowMenuBarAndNotch() {
        let plain = NotchLayout.ScreenGeometry(frame: CGRect(x: 0, y: 0, width: 1920, height: 1080))
        let plainSize = NotchLayout.expandedPanelSize(for: plain)
        let notchedSize = NotchLayout.expandedPanelSize(for: notchedGeometry(height: 37))

        XCTAssertEqual(plainSize, NSSize(width: 636, height: 268))
        XCTAssertEqual(notchedSize.width, plainSize.width)
        XCTAssertEqual(notchedSize.height - 37, plainSize.height - NotchLayout.nonNotchCompactHeight)
    }

    func testExpandedSilhouetteLeavesEarsAndBottomCornersClear() {
        let screen = NotchLayout.ScreenGeometry(frame: CGRect(x: 0, y: 0, width: 1512, height: 982), safeAreaTop: 37)
        let size = NotchLayout.expandedPanelSize(for: screen)
        let ear = MorganizerTheme.Radius.expandedTop
        let path = NotchShape(topCornerRadius: ear, bottomCornerRadius: MorganizerTheme.Radius.expandedBottom)
            .path(in: CGRect(origin: .zero, size: size))

        for x in [ear + 1, size.width - ear - 1] {
            XCTAssertTrue(path.contains(CGPoint(x: x, y: screen.notchHeight)))
            XCTAssertFalse(path.contains(CGPoint(x: x, y: size.height - 1)))
        }
        XCTAssertFalse(path.contains(CGPoint(x: ear - 1, y: size.height / 2)))
        XCTAssertTrue(path.contains(CGPoint(x: size.width / 2, y: size.height - 1)))
        XCTAssertEqual(size.height, screen.notchHeight + MorganizerTheme.Size.expandedHubHeight)
    }

    func testNotchedIdlePanelAddsHoverSlopWithoutChangingVisual() {
        let geometry = notchedGeometry(height: 37)
        let visual = NotchLayout.compactVisualSize(for: geometry, liveActivity: false)
        let panel = NotchLayout.compactPanelSize(for: geometry, liveActivity: false)
        XCTAssertEqual(visual.width, geometry.notchWidth)
        XCTAssertEqual(visual.height, 37)
        XCTAssertEqual(panel.width, visual.width + 4)
        XCTAssertEqual(panel.height, visual.height + 1)
    }

    func testIdleHoverFrameHugsNotchAtTopOfScreen() {
        let screen = notchedGeometry(height: 37)
        let frame = NotchLayout.frame(
            for: NotchLayout.compactPanelSize(for: screen), expanded: false, screen: screen
        )
        XCTAssertEqual(frame.minX, screen.frame.midX - screen.notchWidth / 2 - 2)
        XCTAssertEqual(frame.maxX, screen.frame.midX + screen.notchWidth / 2 + 2)
        XCTAssertEqual(frame.maxY, screen.frame.maxY)
        XCTAssertEqual(frame.minY, screen.frame.maxY - screen.notchHeight - 1)
    }

    func testNotchedLiveActivityUsesTightWingsFlushWithNotchHeight() {
        let geometry = notchedGeometry(height: 32)
        let visual = NotchLayout.compactVisualSize(for: geometry, liveActivity: true)
        let panel = NotchLayout.compactPanelSize(for: geometry, liveActivity: true)
        XCTAssertEqual(visual.width, geometry.notchWidth + 2 * NotchLayout.liveWingWidth)
        XCTAssertEqual(visual.height, geometry.notchHeight)
        XCTAssertEqual(panel.width, visual.width)
        XCTAssertEqual(panel.height, visual.height)
        XCTAssertGreaterThanOrEqual(NotchLayout.liveWingWidth, 68)
        XCTAssertLessThanOrEqual(NotchLayout.liveWingWidth, 80)
        let usableWing = NotchLayout.liveWingWidth
            - NotchLayout.liveWingOuterInset
            - NotchLayout.liveWingInnerInset
        XCTAssertGreaterThanOrEqual(usableWing, 54)
        XCTAssertGreaterThanOrEqual(NotchLayout.liveWingOuterInset, MorganizerTheme.Radius.liveTop)
    }

    func testNotchedCompactDoesNotForceMinimumBodyOverhang() {
        let geometry = notchedGeometry(height: 32)
        XCTAssertEqual(NotchLayout.compactBodyHeight(for: geometry), 32)
        XCTAssertLessThan(geometry.notchHeight, 34)
    }

    func testNotchedCollapsedIdleHeightNeverExceedsSafeArea() {
        let geometry = notchedGeometry(height: 37)
        let idle = NotchLayout.collapsedIdleHeight(for: geometry, chrome: .notch)
        let visual = NotchLayout.compactVisualSize(for: geometry, liveActivity: false, chrome: .notch)
        XCTAssertEqual(idle, 37)
        XCTAssertEqual(visual.height, geometry.notchHeight)
        XCTAssertLessThanOrEqual(visual.height, geometry.safeAreaTop)
        XCTAssertLessThanOrEqual(idle, geometry.safeAreaTop)
    }

    func testNonNotchedIdleNotchMatchesMenuBarHeight() {
        let frame = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let visible = CGRect(x: 0, y: 0, width: 1920, height: 1055)
        let geometry = NotchLayout.ScreenGeometry(frame: frame, visibleFrame: visible)
        XCTAssertEqual(geometry.menuBarHeight, 25)
        XCTAssertEqual(NotchLayout.collapsedIdleHeight(for: geometry, chrome: .notch), 25)
        let visual = NotchLayout.compactVisualSize(for: geometry, liveActivity: false, chrome: .notch)
        XCTAssertEqual(visual.height, 25)
        XCTAssertLessThanOrEqual(visual.height, geometry.menuBarHeight)
        let panel = NotchLayout.frame(
            for: NotchLayout.compactPanelSize(for: geometry, chrome: .notch),
            expanded: false,
            screen: geometry,
            chrome: .notch
        )
        XCTAssertEqual(panel.maxY, frame.maxY, accuracy: 0.5)
        XCTAssertEqual(panel.minY, frame.maxY - 25, accuracy: 0.5)
    }

    func testInactiveMenuBarHidesCollapsedNotchChrome() {
        let frame = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let geometry = NotchLayout.ScreenGeometry(frame: frame, visibleFrame: frame)
        XCTAssertEqual(geometry.menuBarHeight, 0)
        XCTAssertEqual(NotchLayout.collapsedIdleHeight(for: geometry, chrome: .notch), 0)
        let visual = NotchLayout.compactVisualSize(for: geometry, liveActivity: false, chrome: .notch)
        XCTAssertEqual(visual.height, 0)
        let panel = NotchLayout.frame(
            for: NotchLayout.compactPanelSize(for: geometry, chrome: .notch),
            expanded: false,
            screen: geometry,
            chrome: .notch
        )
        XCTAssertEqual(panel.maxY, frame.maxY, accuracy: 0.5)
        XCTAssertEqual(panel.height, 0, accuracy: 0.5)
    }

    func testInactiveNotchedDisplayKeepsHardwareNotchHeightAndTopAnchor() {
        let frame = CGRect(x: 0, y: 0, width: 1512, height: 982)
        let geometry = NotchLayout.ScreenGeometry(
            frame: frame,
            safeAreaTop: 37,
            auxiliaryTopLeftWidth: 200,
            auxiliaryTopRightWidth: 200,
            visibleFrame: frame
        )
        XCTAssertEqual(geometry.menuBarHeight, 0)
        XCTAssertEqual(NotchLayout.collapsedIdleHeight(for: geometry, chrome: .notch), 37)
        let visual = NotchLayout.compactVisualSize(for: geometry, liveActivity: false, chrome: .notch)
        XCTAssertEqual(visual.height, 37)
        XCTAssertLessThanOrEqual(visual.height, geometry.safeAreaTop)
        let panel = NotchLayout.frame(
            for: visual,
            expanded: false,
            screen: geometry,
            chrome: .notch
        )
        XCTAssertEqual(panel.maxY, frame.maxY, accuracy: 0.5)
    }

    func testLiveActivityOnPlainDisplayKeepsCompactBodyHeight() {
        let frame = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let visible = CGRect(x: 0, y: 0, width: 1920, height: 1056)
        let geometry = NotchLayout.ScreenGeometry(frame: frame, visibleFrame: visible)
        let live = NotchLayout.compactVisualSize(for: geometry, liveActivity: true, chrome: .notch)
        XCTAssertEqual(live.height, geometry.menuBarHeight)
        XCTAssertLessThanOrEqual(live.height, geometry.collapsedBandHeight)
        XCTAssertEqual(NotchLayout.compactBodyHeight(for: geometry, chrome: .notch), 32)
    }

    func testDynamicIslandIdleStaysInsideMenuBar() {
        let frame = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let visible = CGRect(x: 0, y: 0, width: 1920, height: 1056)
        let geometry = NotchLayout.ScreenGeometry(frame: frame, visibleFrame: visible)
        let visual = NotchLayout.compactVisualSize(for: geometry, liveActivity: false, chrome: .dynamicIsland)
        let margin = NotchLayout.topMargin(for: .dynamicIsland, screen: geometry)
        XCTAssertEqual(visual.height, geometry.menuBarHeight - margin)
        XCTAssertLessThanOrEqual(
            NotchLayout.collapsedVisualBottomInset(for: geometry, liveActivity: false, chrome: .dynamicIsland),
            geometry.collapsedBandHeight
        )
        let panel = NotchLayout.frame(
            for: NotchLayout.compactPanelSize(for: geometry, chrome: .dynamicIsland),
            expanded: false,
            screen: geometry,
            chrome: .dynamicIsland
        )
        XCTAssertEqual(panel.maxY, frame.maxY - margin, accuracy: 0.5)
        let expanded = NotchLayout.expandedPanelSize(for: geometry, chrome: .dynamicIsland)
        XCTAssertEqual(expanded.height, NotchLayout.dynamicIslandHeight + MorganizerTheme.Size.expandedHubHeight)
        XCTAssertGreaterThan(expanded.height, geometry.menuBarHeight)
    }

    func testCollapsedIslandStaysInsideMenuBarOnNotchedAndPlainDisplays() {
        let notched = NotchLayout.ScreenGeometry(
            frame: CGRect(x: 0, y: 0, width: 1728, height: 1117),
            safeAreaTop: 37,
            auxiliaryTopLeftWidth: 220,
            auxiliaryTopRightWidth: 220,
            visibleFrame: CGRect(x: 0, y: 0, width: 1728, height: 1080)
        )
        let plain = NotchLayout.ScreenGeometry(
            frame: CGRect(x: 0, y: 0, width: 2560, height: 1440),
            visibleFrame: CGRect(x: 0, y: 0, width: 2560, height: 1410)
        )
        XCTAssertEqual(notched.menuBarHeight, 37)
        XCTAssertEqual(plain.menuBarHeight, 30)

        for chrome in [IslandChromeStyle.notch, .dynamicIsland] {
            for live in [false, true] {
                let notchedInset = NotchLayout.collapsedVisualBottomInset(
                    for: notched,
                    liveActivity: live,
                    chrome: chrome
                )
                let plainInset = NotchLayout.collapsedVisualBottomInset(
                    for: plain,
                    liveActivity: live,
                    chrome: chrome
                )
                XCTAssertLessThanOrEqual(notchedInset, notched.collapsedBandHeight)
                XCTAssertLessThanOrEqual(plainInset, plain.collapsedBandHeight)
            }
        }

        XCTAssertEqual(
            NotchLayout.collapsedIdleHeight(for: notched, chrome: .notch),
            notched.notchHeight
        )
        XCTAssertEqual(
            NotchLayout.collapsedIdleHeight(for: plain, chrome: .notch),
            plain.menuBarHeight
        )
    }

    func testMetricsUsesMainScreenFrameWhenAvailable() throws {
        guard let screen = NSScreen.main else {
            throw XCTSkip("No main screen in test host")
        }
        let geometry = NotchLayout.ScreenGeometry(screen: screen)
        let chrome = NotchLayout.chromeStyle(setting: .notch, screen: geometry)
        let size = NotchLayout.compactPanelSize(for: geometry, chrome: chrome)
        let panel = NotchLayout.metrics(for: size, expanded: false, screen: screen, chrome: chrome)
        XCTAssertEqual(panel.midX, screen.frame.midX, accuracy: 1)
        XCTAssertEqual(panel.maxY, screen.frame.maxY, accuracy: 1)
    }

    private func notchedGeometry(height: CGFloat) -> NotchLayout.ScreenGeometry {
        NotchLayout.ScreenGeometry(
            frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            safeAreaTop: height,
            auxiliaryTopLeftWidth: 200,
            auxiliaryTopRightWidth: 200
        )
    }
}
