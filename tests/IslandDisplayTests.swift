import AppKit
import XCTest
@testable import MorganizerLib

final class IslandDisplayTests: XCTestCase {
    func testActiveExternalDisplayHostsTheIsland() {
        let screens = dualDisplayArrangement()
        let query = IslandDisplay.HostQuery(pointer: CGPoint(x: 2400, y: 400))

        let host = IslandDisplay.hostScreenIndex(in: screens, query: query)

        XCTAssertEqual(host, 1)
        XCTAssertTrue(IslandDisplay.presentsIsland(onScreen: 1, hostIndex: host))
        XCTAssertFalse(IslandDisplay.presentsIsland(onScreen: 0, hostIndex: host))
        XCTAssertFalse(screens[1].hasNotch)
    }

    func testActiveExternalDisplayKeepsHoverAndDragExpansionGeometry() {
        let geometry = externalGeometry()
        let chrome = NotchLayout.chromeStyle(setting: .notch, screen: geometry)
        XCTAssertEqual(chrome, .notch)

        let compact = NotchLayout.compactPanelSize(for: geometry, liveActivity: false, chrome: chrome)
        XCTAssertGreaterThan(compact.width, 0)
        XCTAssertGreaterThan(compact.height, 0)
        XCTAssertEqual(compact.height, geometry.menuBarHeight)

        let compactFrame = NotchLayout.frame(
            for: compact,
            expanded: false,
            screen: geometry,
            chrome: chrome
        )
        XCTAssertEqual(compactFrame.maxY, geometry.frame.maxY, accuracy: 0.5)
        XCTAssertEqual(compactFrame.midX, geometry.frame.midX, accuracy: 0.5)
        XCTAssertTrue(geometry.frame.contains(CGPoint(x: compactFrame.midX, y: compactFrame.midY)))

        let expanded = NotchLayout.expandedPanelSize(for: geometry, chrome: chrome)
        let expandedFrame = NotchLayout.frame(
            for: expanded,
            expanded: true,
            screen: geometry,
            chrome: chrome
        )
        XCTAssertEqual(expandedFrame.maxY, geometry.frame.maxY, accuracy: 0.5)
        XCTAssertGreaterThan(expandedFrame.height, compactFrame.height)

        let model = IslandViewModel()
        model.hoverEntered()
        waitForMainQueue(after: 0.22)
        XCTAssertTrue(model.expanded)

        model.collapse()
        model.fileDragEntered()
        XCTAssertTrue(model.expanded)
        XCTAssertEqual(model.selectedModuleID, IslandViewModel.shelfModuleID)
        XCTAssertTrue(model.fileDragActive)
    }

    func testAutomaticChromeUsesCapsuleOnActiveExternalDisplay() {
        let geometry = externalGeometry()
        XCTAssertFalse(geometry.hasPhysicalNotch)
        XCTAssertEqual(NotchLayout.chromeStyle(setting: .automatic, screen: geometry), .dynamicIsland)

        let compact = NotchLayout.compactVisualSize(
            for: geometry,
            liveActivity: false,
            chrome: .dynamicIsland
        )
        XCTAssertEqual(compact.height, NotchLayout.collapsedIdleHeight(for: geometry, chrome: .dynamicIsland))
        XCTAssertLessThanOrEqual(
            NotchLayout.collapsedVisualBottomInset(for: geometry, liveActivity: false, chrome: .dynamicIsland),
            geometry.collapsedBandHeight
        )
        XCTAssertGreaterThan(compact.width, 0)
    }

    func testInactiveDisplaysDoNotPresentIslandOrOverhang() {
        let screens = dualDisplayArrangement()
        let host = IslandDisplay.hostScreenIndex(
            in: screens,
            query: IslandDisplay.HostQuery(pointer: CGPoint(x: 2400, y: 500), currentHostIndex: 0)
        )
        XCTAssertEqual(host, 1)

        let builtIn = notchedGeometry()
        let external = externalGeometry()
        XCTAssertFalse(IslandDisplay.presentsIsland(onScreen: 0, hostIndex: host))
        XCTAssertEqual(
            IslandDisplay.collapsedIdleOverhang(on: builtIn, chrome: .notch, hostsIsland: false),
            0
        )
        XCTAssertEqual(
            IslandDisplay.collapsedIdleOverhang(on: external, chrome: .notch, hostsIsland: true),
            0
        )

        let hostFrame = NotchLayout.frame(
            for: NotchLayout.compactPanelSize(for: external, chrome: .notch),
            expanded: false,
            screen: external,
            chrome: .notch
        )
        XCTAssertFalse(builtIn.frame.intersects(hostFrame))
        XCTAssertEqual(hostFrame.maxY, external.frame.maxY, accuracy: 0.5)
    }

    func testInactiveNonNotchMenuBarHidesCollapsedChromeWithoutOverhang() {
        let frame = CGRect(x: 1512, y: 0, width: 1920, height: 1080)
        let inactive = NotchLayout.ScreenGeometry(frame: frame, visibleFrame: frame)
        XCTAssertEqual(inactive.menuBarHeight, 0)
        XCTAssertEqual(NotchLayout.collapsedIdleHeight(for: inactive, chrome: .notch), 0)
        XCTAssertEqual(
            IslandDisplay.collapsedIdleOverhang(on: inactive, chrome: .notch, hostsIsland: true),
            0
        )
        XCTAssertEqual(
            IslandDisplay.collapsedIdleOverhang(on: inactive, chrome: .notch, hostsIsland: false),
            0
        )

        let panel = NotchLayout.frame(
            for: NotchLayout.compactPanelSize(for: inactive, chrome: .notch),
            expanded: false,
            screen: inactive,
            chrome: .notch
        )
        XCTAssertEqual(panel.maxY, frame.maxY, accuracy: 0.5)
        XCTAssertEqual(panel.height, 0, accuracy: 0.5)
    }

    func testSwitchingActiveDisplayMovesIslandBetweenNotchedAndExternal() {
        let screens = dualDisplayArrangement()
        var host = IslandDisplay.hostScreenIndex(
            in: screens,
            query: IslandDisplay.HostQuery(pointer: CGPoint(x: 700, y: 400))
        )
        XCTAssertEqual(host, 0)

        host = IslandDisplay.hostScreenIndex(
            in: screens,
            query: IslandDisplay.HostQuery(
                pointer: CGPoint(x: 2400, y: 400),
                currentHostIndex: host
            )
        )
        XCTAssertEqual(host, 1)

        let builtIn = notchedGeometry()
        let external = externalGeometry()
        XCTAssertEqual(NotchLayout.chromeStyle(setting: .automatic, screen: builtIn), .notch)
        XCTAssertEqual(NotchLayout.chromeStyle(setting: .automatic, screen: external), .dynamicIsland)
        XCTAssertEqual(
            NotchLayout.collapsedIdleHeight(for: builtIn, chrome: .notch),
            builtIn.notchHeight
        )
        XCTAssertEqual(
            NotchLayout.collapsedIdleHeight(for: external, chrome: .notch),
            external.menuBarHeight
        )

        let builtInFrame = NotchLayout.frame(
            for: NotchLayout.compactPanelSize(for: builtIn, chrome: .notch),
            expanded: false,
            screen: builtIn,
            chrome: .notch
        )
        let externalFrame = NotchLayout.frame(
            for: NotchLayout.compactPanelSize(for: external, chrome: .dynamicIsland),
            expanded: false,
            screen: external,
            chrome: .dynamicIsland
        )
        XCTAssertEqual(builtInFrame.maxY, builtIn.frame.maxY, accuracy: 0.5)
        XCTAssertEqual(builtInFrame.midX, builtIn.frame.midX, accuracy: 0.5)
        XCTAssertEqual(
            externalFrame.maxY,
            external.frame.maxY - NotchLayout.dynamicIslandTopMargin,
            accuracy: 0.5
        )
        XCTAssertEqual(externalFrame.midX, external.frame.midX, accuracy: 0.5)
        XCTAssertNotEqual(builtInFrame.midX, externalFrame.midX)

        host = IslandDisplay.hostScreenIndex(
            in: screens,
            query: IslandDisplay.HostQuery(
                pointer: CGPoint(x: 720, y: 420),
                currentHostIndex: host
            )
        )
        XCTAssertEqual(host, 0)
    }

    func testTinyPointerMovementAcrossDisplayEdgeDoesNotMoveIsland() {
        let screens = dualDisplayArrangement()
        let justInsideExternal = CGPoint(x: 1512 + 4, y: 400)
        let host = IslandDisplay.hostScreenIndex(
            in: screens,
            query: IslandDisplay.HostQuery(
                pointer: justInsideExternal,
                currentHostIndex: 0
            )
        )
        XCTAssertEqual(host, 0)

        let clearlyInsideExternal = CGPoint(
            x: 1512 + IslandDisplay.displaySwitchInset + 2,
            y: 400
        )
        let moved = IslandDisplay.hostScreenIndex(
            in: screens,
            query: IslandDisplay.HostQuery(
                pointer: clearlyInsideExternal,
                currentHostIndex: 0
            )
        )
        XCTAssertEqual(moved, 1)
    }

    func testExpandedIslandDoesNotFollowPointerToAnotherDisplay() {
        let screens = dualDisplayArrangement()
        let host = IslandDisplay.hostScreenIndex(
            in: screens,
            query: IslandDisplay.HostQuery(
                pointer: CGPoint(x: 2400, y: 400),
                currentHostIndex: 0,
                expanded: true
            )
        )
        XCTAssertEqual(host, 0)
    }

    func testFileDragDoesNotMoveIslandUntilTopCenterOfAnotherDisplay() {
        let screens = dualDisplayArrangement()
        let stay = IslandDisplay.hostScreenIndex(
            in: screens,
            query: IslandDisplay.HostQuery(
                pointer: CGPoint(x: 2400, y: 400),
                currentHostIndex: 0,
                fileDragInProgress: true
            )
        )
        XCTAssertEqual(stay, 0)

        let summoned = IslandDisplay.hostScreenIndex(
            in: screens,
            query: IslandDisplay.HostQuery(
                pointer: CGPoint(x: externalGeometry().frame.midX, y: externalGeometry().frame.maxY - 8),
                currentHostIndex: 0,
                fileDragInProgress: true
            )
        )
        XCTAssertEqual(summoned, 1)
    }

    func testFileDragToTopCenterAutoExpandsShelf() {
        let geometry = externalGeometry()
        let topCenter = CGPoint(x: geometry.frame.midX, y: geometry.frame.maxY - 4)
        XCTAssertTrue(IslandDisplay.isTopCenter(topCenter, of: geometry.frame))
        XCTAssertFalse(
            IslandDisplay.isTopCenter(CGPoint(x: geometry.frame.minX + 20, y: geometry.frame.maxY - 4), of: geometry.frame)
        )

        let model = IslandViewModel()
        model.fileDragEntered()
        XCTAssertTrue(model.expanded)
        XCTAssertFalse(model.pinnedOpen)
        XCTAssertTrue(model.fileDragActive)
        XCTAssertEqual(model.selectedModuleID, IslandViewModel.shelfModuleID)

        let expanded = NotchLayout.expandedPanelSize(for: geometry, chrome: .notch)
        let frame = NotchLayout.frame(
            for: expanded,
            expanded: true,
            screen: geometry,
            chrome: .notch
        )
        XCTAssertEqual(frame.maxY, geometry.frame.maxY, accuracy: 0.5)
        XCTAssertEqual(frame.midX, geometry.frame.midX, accuracy: 0.5)
        XCTAssertTrue(IslandDisplay.isTopCenter(CGPoint(x: frame.midX, y: frame.maxY - 1), of: geometry.frame))
    }

    func testFileDragOnBuiltInTopCenterKeepsHostAndExpandsShelf() {
        let screens = dualDisplayArrangement()
        let builtIn = notchedGeometry()
        let host = IslandDisplay.hostScreenIndex(
            in: screens,
            query: IslandDisplay.HostQuery(
                pointer: CGPoint(x: builtIn.frame.midX, y: builtIn.frame.maxY - 6),
                currentHostIndex: 0,
                fileDragInProgress: true
            )
        )
        XCTAssertEqual(host, 0)

        let model = IslandViewModel()
        model.fileDragEntered()
        XCTAssertTrue(model.expanded)
        XCTAssertEqual(model.selectedModuleID, IslandViewModel.shelfModuleID)
    }

    func testPointerOnBuiltInNotchedDisplayHostsIslandThere() {
        let screens = dualDisplayArrangement()
        let host = IslandDisplay.hostScreenIndex(
            in: screens,
            query: IslandDisplay.HostQuery(pointer: CGPoint(x: 756, y: 200))
        )
        XCTAssertEqual(host, 0)
        XCTAssertTrue(screens[0].hasNotch)
        XCTAssertEqual(NotchLayout.chromeStyle(setting: .automatic, screen: notchedGeometry()), .notch)
    }

    func testKeyboardFocusIsFallbackWhenPointerIsOffAllDisplays() {
        let screens = [
            IslandDisplay.Screen(
                frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
                hasNotch: true,
                isPrimary: true,
                isKeyboardFocus: false
            ),
            IslandDisplay.Screen(
                frame: CGRect(x: 1512, y: 0, width: 1920, height: 1080),
                hasNotch: false,
                isPrimary: false,
                isKeyboardFocus: true
            )
        ]
        let host = IslandDisplay.hostScreenIndex(
            in: screens,
            query: IslandDisplay.HostQuery(pointer: CGPoint(x: -40, y: -40))
        )
        XCTAssertEqual(host, 1)
    }

    func testLiveActivityOnActiveExternalDisplayKeepsCompactBody() {
        let geometry = externalGeometry()
        let live = NotchLayout.compactVisualSize(for: geometry, liveActivity: true, chrome: .notch)
        XCTAssertEqual(live.height, geometry.menuBarHeight)
        XCTAssertLessThanOrEqual(live.height, geometry.collapsedBandHeight)
        XCTAssertEqual(live.width, NotchLayout.notchWidthFallback + 2 * NotchLayout.liveWingWidth)

        let capsule = NotchLayout.compactVisualSize(
            for: geometry,
            liveActivity: true,
            chrome: .dynamicIsland
        )
        XCTAssertEqual(capsule.width, NotchLayout.dynamicIslandLiveWidth)
        XCTAssertEqual(
            capsule.height,
            NotchLayout.collapsedCompactHeight(for: geometry, liveActivity: true, chrome: .dynamicIsland)
        )
        XCTAssertLessThanOrEqual(
            NotchLayout.collapsedVisualBottomInset(for: geometry, liveActivity: true, chrome: .dynamicIsland),
            geometry.collapsedBandHeight
        )
    }

    func testSingleDisplayPointerMoveSkipsHostReevaluationWithoutFileDrag() {
        XCTAssertFalse(
            IslandDisplay.shouldReevaluateHostOnPointerMove(
                screenCount: 1,
                fileDragInProgress: false
            )
        )
        let screens = [
            IslandDisplay.Screen(
                frame: CGRect(x: 0, y: 0, width: 1280, height: 800),
                hasNotch: false,
                isPrimary: true
            )
        ]
        let host = IslandDisplay.hostScreenIndex(
            in: screens,
            query: IslandDisplay.HostQuery(pointer: CGPoint(x: 640, y: 200), currentHostIndex: 0)
        )
        XCTAssertEqual(host, 0)
        XCTAssertEqual(
            IslandDisplay.hostScreenIndex(
                in: screens,
                query: IslandDisplay.HostQuery(pointer: CGPoint(x: 40, y: 760), currentHostIndex: 0)
            ),
            0
        )
    }

    func testSingleDisplayFileDragStillReevaluatesHostOnPointerMove() {
        XCTAssertTrue(
            IslandDisplay.shouldReevaluateHostOnPointerMove(
                screenCount: 1,
                fileDragInProgress: true
            )
        )
    }

    func testMultiDisplayPointerMoveReevaluatesHostScreen() {
        XCTAssertTrue(
            IslandDisplay.shouldReevaluateHostOnPointerMove(
                screenCount: 2,
                fileDragInProgress: false
            )
        )
        let screens = dualDisplayArrangement()
        let host = IslandDisplay.hostScreenIndex(
            in: screens,
            query: IslandDisplay.HostQuery(
                pointer: CGPoint(x: 2400, y: 400),
                currentHostIndex: 0
            )
        )
        XCTAssertEqual(host, 1)
    }

    func testHostSelectionDoesNotPreferNotchOverActiveExternalDisplay() {
        let screens = dualDisplayArrangement()
        XCTAssertTrue(screens[0].hasNotch)
        XCTAssertFalse(screens[1].hasNotch)
        let host = IslandDisplay.hostScreenIndex(
            in: screens,
            query: IslandDisplay.HostQuery(
                pointer: CGPoint(x: 2500, y: 300),
                currentHostIndex: 0
            )
        )
        XCTAssertEqual(host, 1)
    }

    private func dualDisplayArrangement() -> [IslandDisplay.Screen] {
        [
            IslandDisplay.Screen(
                frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
                hasNotch: true,
                isPrimary: true
            ),
            IslandDisplay.Screen(
                frame: CGRect(x: 1512, y: 0, width: 1920, height: 1080),
                hasNotch: false,
                isPrimary: false
            )
        ]
    }

    private func notchedGeometry() -> NotchLayout.ScreenGeometry {
        NotchLayout.ScreenGeometry(
            frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            safeAreaTop: 37,
            auxiliaryTopLeftWidth: 200,
            auxiliaryTopRightWidth: 200,
            visibleFrame: CGRect(x: 0, y: 0, width: 1512, height: 945)
        )
    }

    private func externalGeometry() -> NotchLayout.ScreenGeometry {
        NotchLayout.ScreenGeometry(
            frame: CGRect(x: 1512, y: 0, width: 1920, height: 1080),
            visibleFrame: CGRect(x: 1512, y: 0, width: 1920, height: 1055)
        )
    }

    private func waitForMainQueue(after delay: TimeInterval) {
        let checkpoint = expectation(description: "main queue checkpoint")
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            checkpoint.fulfill()
        }
        wait(for: [checkpoint], timeout: 1)
    }
}
