import AppKit
import SwiftUI
import XCTest
@testable import MorganizerLib

private final class RankedLiveModule: MorganizerModule {
    let id: String
    let title: String
    let systemImage = "circle"
    @Published var isEnabled = true
    let showsCompactLiveActivity: Bool
    let compactLiveActivityRank: Int

    init(id: String, rank: Int, live: Bool) {
        self.id = id
        self.title = id
        self.compactLiveActivityRank = rank
        self.showsCompactLiveActivity = live
    }

    func compactContent() -> some View { Text(title) }
    func expandedContent() -> some View { Text(title) }
    func start() {}
    func stop() {}
}

final class IslandStyleTests: XCTestCase {
    func testAutomaticUsesNotchWhenSafeAreaTopIsPositive() {
        XCTAssertEqual(IslandStyle.automatic.resolved(hasNotch: true), .notch)
        let screen = notchedGeometry()
        XCTAssertTrue(screen.hasPhysicalNotch)
        XCTAssertEqual(NotchLayout.chromeStyle(setting: .automatic, screen: screen), .notch)
    }

    func testAutomaticUsesDynamicIslandWhenSafeAreaTopIsZero() {
        XCTAssertEqual(IslandStyle.automatic.resolved(hasNotch: false), .dynamicIsland)
        let screen = plainGeometry()
        XCTAssertFalse(screen.hasPhysicalNotch)
        XCTAssertEqual(NotchLayout.chromeStyle(setting: .automatic, screen: screen), .dynamicIsland)
    }

    func testForcedNotchIgnoresMissingHardwareNotch() {
        XCTAssertEqual(IslandStyle.notch.resolved(hasNotch: false), .notch)
        XCTAssertEqual(IslandStyle.notch.resolved(hasNotch: true), .notch)
        XCTAssertEqual(NotchLayout.chromeStyle(setting: .notch, screen: plainGeometry()), .notch)
        XCTAssertEqual(NotchLayout.chromeStyle(setting: .notch, screen: notchedGeometry()), .notch)
    }

    func testForcedDynamicIslandIgnoresHardwareNotch() {
        XCTAssertEqual(IslandStyle.dynamicIsland.resolved(hasNotch: true), .dynamicIsland)
        XCTAssertEqual(IslandStyle.dynamicIsland.resolved(hasNotch: false), .dynamicIsland)
        XCTAssertEqual(
            NotchLayout.chromeStyle(setting: .dynamicIsland, screen: notchedGeometry()),
            .dynamicIsland
        )
    }

    func testDynamicIslandIdleCapsuleFloatsBelowTopEdge() {
        let screen = plainGeometry()
        let visual = NotchLayout.compactVisualSize(for: screen, liveActivity: false, chrome: .dynamicIsland)
        let panelSize = NotchLayout.compactPanelSize(for: screen, liveActivity: false, chrome: .dynamicIsland)
        let panel = NotchLayout.frame(for: panelSize, expanded: false, screen: screen, chrome: .dynamicIsland)

        XCTAssertEqual(visual.width, NotchLayout.dynamicIslandIdleWidth)
        XCTAssertEqual(visual.height, NotchLayout.collapsedIdleHeight(for: screen, chrome: .dynamicIsland))
        XCTAssertLessThanOrEqual(
            NotchLayout.collapsedVisualBottomInset(for: screen, liveActivity: false, chrome: .dynamicIsland),
            screen.collapsedBandHeight
        )
        XCTAssertEqual(panelSize.width, visual.width + 2 * NotchLayout.dynamicIslandHoverSlop)
        XCTAssertEqual(panelSize.height, visual.height + NotchLayout.dynamicIslandHoverSlop)
        XCTAssertEqual(panel.midX, screen.frame.midX, accuracy: 0.5)

        XCTAssertEqual(
            panel.maxY,
            screen.frame.maxY - NotchLayout.topMargin(for: .dynamicIsland, screen: screen),
            accuracy: 0.5
        )
        XCTAssertGreaterThanOrEqual(NotchLayout.dynamicIslandTopMargin, 6)
        XCTAssertLessThanOrEqual(NotchLayout.dynamicIslandTopMargin, 8)
        XCTAssertLessThan(panel.maxY, screen.frame.maxY)
    }

    func testDynamicIslandExpandKeepsTheSameTopEdge() {
        let screen = plainGeometry()
        let compactVisual = NotchLayout.compactVisualSize(for: screen, liveActivity: false, chrome: .dynamicIsland)
        let compactPanel = NotchLayout.compactPanelSize(for: screen, liveActivity: false, chrome: .dynamicIsland)
        let compactFrame = NotchLayout.frame(for: compactPanel, expanded: false, screen: screen, chrome: .dynamicIsland)
        let expandedSize = NotchLayout.expandedPanelSize(for: screen, chrome: .dynamicIsland)
        let expandedFrame = NotchLayout.frame(for: expandedSize, expanded: true, screen: screen, chrome: .dynamicIsland)

        XCTAssertEqual(compactFrame.maxY, expandedFrame.maxY, accuracy: 0.5)
        XCTAssertEqual(compactVisual.height, NotchLayout.collapsedIdleHeight(for: screen, chrome: .dynamicIsland))
        XCTAssertEqual(compactPanel.height, compactVisual.height + NotchLayout.dynamicIslandHoverSlop)
        XCTAssertGreaterThan(expandedSize.height, screen.menuBarHeight)
    }

    func testNotchChromeUsesPureBlackHubBackground() {
        XCTAssertEqual(MorganizerTheme.ColorToken.hubBackground, Color.black)
    }

    func testDynamicIslandLiveActivityWidensCapsule() {
        let screen = notchedGeometry()
        let idle = NotchLayout.compactVisualSize(for: screen, liveActivity: false, chrome: .dynamicIsland)
        let live = NotchLayout.compactVisualSize(for: screen, liveActivity: true, chrome: .dynamicIsland)
        XCTAssertEqual(idle.width, NotchLayout.dynamicIslandIdleWidth)
        XCTAssertEqual(live.width, NotchLayout.dynamicIslandLiveWidth)
        XCTAssertGreaterThan(live.width, idle.width)
        XCTAssertEqual(live.height, idle.height)
    }

    func testNotchLiveActivityKeepsHardwareNotchGapAndWings() {
        let screen = notchedGeometry()
        let live = NotchLayout.compactVisualSize(for: screen, liveActivity: true, chrome: .notch)
        XCTAssertEqual(live.width, screen.notchWidth + 2 * NotchLayout.liveWingWidth)
        XCTAssertEqual(live.height, screen.notchHeight)
        let frame = NotchLayout.frame(
            for: live,
            expanded: false,
            screen: screen,
            chrome: .notch
        )
        XCTAssertEqual(frame.maxY, screen.frame.maxY, accuracy: 0.5)
    }

    func testForcedNotchOnPlainDisplayStaysTopAnchored() {
        let screen = plainGeometry()
        let visual = NotchLayout.compactVisualSize(for: screen, liveActivity: false, chrome: .notch)
        let frame = NotchLayout.frame(for: visual, expanded: false, screen: screen, chrome: .notch)
        XCTAssertEqual(visual.width, NotchLayout.notchWidthFallback)
        XCTAssertEqual(visual.height, screen.menuBarHeight)
        XCTAssertEqual(visual.height, NotchLayout.fallbackMenuBarHeight)
        XCTAssertEqual(frame.maxY, screen.frame.maxY, accuracy: 0.5)
    }

    func testExpandedDynamicIslandKeepsHubSizeAndTopMargin() {
        let screen = plainGeometry()
        let size = NotchLayout.expandedPanelSize(for: screen, chrome: .dynamicIsland)
        XCTAssertEqual(size.width, 636)
        XCTAssertEqual(size.height, NotchLayout.dynamicIslandHeight + 236)
        let frame = NotchLayout.frame(for: size, expanded: true, screen: screen, chrome: .dynamicIsland)
        XCTAssertEqual(
            frame.maxY,
            screen.frame.maxY - NotchLayout.topMargin(for: .dynamicIsland, screen: screen),
            accuracy: 0.5
        )
        XCTAssertEqual(frame.midX, screen.frame.midX, accuracy: 0.5)
    }

    func testDynamicIslandShapeIsFullyRoundedCapsuleWhenCollapsed() {
        let size = CGSize(width: NotchLayout.dynamicIslandIdleWidth, height: NotchLayout.dynamicIslandHeight)
        let path = DynamicIslandShape(cornerRadius: NotchLayout.dynamicIslandHeight / 2)
            .path(in: CGRect(origin: .zero, size: size))
        XCTAssertTrue(path.contains(CGPoint(x: size.width / 2, y: size.height / 2)))
        XCTAssertFalse(path.contains(CGPoint(x: 0.5, y: 0.5)))
        XCTAssertTrue(path.contains(CGPoint(x: size.width / 2, y: 1)))
    }

    func testLiveActivityPriorityPrefersHUDThenFocusThenMediaThenSystem() {
        let hud = RankedLiveModule(id: "hud", rank: 40, live: true)
        let focus = RankedLiveModule(id: "focus", rank: 30, live: true)
        let media = RankedLiveModule(id: "media", rank: 20, live: true)
        let system = RankedLiveModule(id: "system", rank: 10, live: true)
        let idle = RankedLiveModule(id: "notes", rank: 90, live: false)

        XCTAssertEqual(
            IslandController.liveCompactModule(in: [system, media, focus, hud, idle])?.id,
            "hud"
        )
        XCTAssertEqual(
            IslandController.liveCompactModule(in: [system, media, focus, idle])?.id,
            "focus"
        )
        XCTAssertEqual(
            IslandController.liveCompactModule(in: [system, media, idle])?.id,
            "media"
        )
        XCTAssertEqual(
            IslandController.liveCompactModule(in: [system, idle])?.id,
            "system"
        )
        XCTAssertNil(IslandController.liveCompactModule(in: [idle]))
    }

    func testModuleRanksMatchLiveActivityPriority() {
        XCTAssertGreaterThan(HUDModule().compactLiveActivityRank, FocusModule().compactLiveActivityRank)
        XCTAssertGreaterThan(FocusModule().compactLiveActivityRank, MediaModule().compactLiveActivityRank)
        XCTAssertGreaterThan(MediaModule().compactLiveActivityRank, SystemModule().compactLiveActivityRank)
        XCTAssertFalse(SystemModule().showsCompactLiveActivity)
        XCTAssertFalse(MediaModule().showsCompactLiveActivity)
        XCTAssertFalse(FocusModule().showsCompactLiveActivity)
        XCTAssertFalse(HUDModule().showsCompactLiveActivity)
    }

    private func notchedGeometry() -> NotchLayout.ScreenGeometry {
        NotchLayout.ScreenGeometry(
            frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            safeAreaTop: 32,
            auxiliaryTopLeftWidth: 200,
            auxiliaryTopRightWidth: 200
        )
    }

    private func plainGeometry() -> NotchLayout.ScreenGeometry {
        NotchLayout.ScreenGeometry(frame: CGRect(x: 0, y: 0, width: 1920, height: 1080))
    }
}
