import AppKit
import CoreGraphics
import SwiftUI
import XCTest
@testable import MorganizerLib

private enum WindowControlFixtures {
    static let primaryMaxY: CGFloat = 900

    static let primary = WindowControlScreen(
        frame: CGRect(x: 0, y: 0, width: 1440, height: 900),
        visibleFrame: CGRect(x: 0, y: 0, width: 1440, height: 875)
    )
    static let right = WindowControlScreen(
        frame: CGRect(x: 1440, y: 0, width: 1920, height: 1080),
        visibleFrame: CGRect(x: 1440, y: 0, width: 1920, height: 1055)
    )
    static let left = WindowControlScreen(
        frame: CGRect(x: -1280, y: 0, width: 1280, height: 800),
        visibleFrame: CGRect(x: -1280, y: 0, width: 1280, height: 775)
    )
    static let above = WindowControlScreen(
        frame: CGRect(x: 0, y: 900, width: 1440, height: 900),
        visibleFrame: CGRect(x: 0, y: 900, width: 1440, height: 900)
    )
    static let below = WindowControlScreen(
        frame: CGRect(x: 0, y: -1080, width: 1920, height: 1080),
        visibleFrame: CGRect(x: 0, y: -1080, width: 1920, height: 1080)
    )
}

final class WindowControlGeometryConversionTests: XCTestCase {
    func testPrimaryDisplayRoundTrip() {
        let appKit = CGRect(x: 100, y: 200, width: 400, height: 300)
        let ax = WindowControlGeometry.axFrame(fromAppKit: appKit, primaryMaxY: 900)
        XCTAssertEqual(ax.origin.x, 100)
        XCTAssertEqual(ax.origin.y, 400)
        XCTAssertEqual(
            WindowControlGeometry.appKitFrame(fromAX: ax, primaryMaxY: 900),
            appKit
        )
    }

    func testDisplayToTheRightKeepsPositiveX() {
        let appKit = CGRect(x: 1540, y: 100, width: 400, height: 300)
        let ax = WindowControlGeometry.axFrame(fromAppKit: appKit, primaryMaxY: 900)
        XCTAssertEqual(ax.origin.x, 1540)
        XCTAssertEqual(ax.origin.y, 500)
        XCTAssertEqual(
            WindowControlGeometry.appKitFrame(fromAX: ax, primaryMaxY: 900),
            appKit
        )
    }

    func testDisplayToTheLeftKeepsNegativeX() {
        let appKit = CGRect(x: -1800, y: 100, width: 400, height: 300)
        let ax = WindowControlGeometry.axFrame(fromAppKit: appKit, primaryMaxY: 900)
        XCTAssertEqual(ax.origin.x, -1800)
        XCTAssertEqual(ax.origin.y, 500)
        XCTAssertEqual(
            WindowControlGeometry.appKitFrame(fromAX: ax, primaryMaxY: 900),
            appKit
        )
    }

    func testDisplayAbovePrimaryUsesNegativeAXY() {
        let appKit = CGRect(x: 100, y: 1000, width: 400, height: 300)
        let ax = WindowControlGeometry.axFrame(fromAppKit: appKit, primaryMaxY: 900)
        XCTAssertEqual(ax.origin.x, 100)
        XCTAssertEqual(ax.origin.y, -400)
        XCTAssertEqual(
            WindowControlGeometry.appKitFrame(fromAX: ax, primaryMaxY: 900),
            appKit
        )
    }

    func testDisplayBelowPrimaryUsesAXYBeyondPrimaryHeight() {
        let appKit = CGRect(x: 100, y: -900, width: 400, height: 300)
        let ax = WindowControlGeometry.axFrame(fromAppKit: appKit, primaryMaxY: 900)
        XCTAssertEqual(ax.origin.x, 100)
        XCTAssertEqual(ax.origin.y, 1500)
        XCTAssertEqual(
            WindowControlGeometry.appKitFrame(fromAX: ax, primaryMaxY: 900),
            appKit
        )
    }
}

final class WindowControlGeometryScreenTests: XCTestCase {
    func testLargestIntersectionWinsWhenWindowSpansDisplays() {
        let screens = [WindowControlFixtures.primary, WindowControlFixtures.right]
        let window = CGRect(x: 1300, y: 100, width: 400, height: 300)
        XCTAssertEqual(WindowControlGeometry.screenIndex(containing: window, screens: screens), 1)
    }

    func testCenterPointFallbackWhenIntersectionIsEmpty() {
        let screens = [WindowControlFixtures.primary, WindowControlFixtures.right]
        let window = CGRect(x: 1600, y: 200, width: 0, height: 0)
        XCTAssertEqual(WindowControlGeometry.screenIndex(containing: window, screens: screens), 1)
    }

    func testNextScreenWrapsAround() {
        XCTAssertEqual(WindowControlGeometry.nextScreenIndex(after: 0, count: 3), 1)
        XCTAssertEqual(WindowControlGeometry.nextScreenIndex(after: 2, count: 3), 0)
        XCTAssertNil(WindowControlGeometry.nextScreenIndex(after: 0, count: 1))
    }
}

final class WindowControlGeometryMoveTests: XCTestCase {
    func testSingleDisplayIsNoOp() {
        let window = CGRect(x: 80, y: 60, width: 400, height: 300)
        XCTAssertNil(
            WindowControlGeometry.frameMovedToNextDisplay(
                windowFrame: window,
                screens: [WindowControlFixtures.primary]
            )
        )
    }

    func testMovesFromPrimaryToRightDisplayPreservingRelativeOrigin() {
        let window = CGRect(x: 144, y: 87.5, width: 400, height: 300)
        let moved = WindowControlGeometry.frameMovedToNextDisplay(
            windowFrame: window,
            screens: [WindowControlFixtures.primary, WindowControlFixtures.right]
        )
        XCTAssertEqual(moved?.width, 400)
        XCTAssertEqual(moved?.height, 300)
        XCTAssertEqual(moved?.minX ?? 0, 1440 + 192, accuracy: 0.001)
        XCTAssertEqual(moved?.minY ?? 0, 105.5, accuracy: 0.001)
    }

    func testMovesFromPrimaryToLeftDisplay() {
        let window = CGRect(x: 144, y: 87.5, width: 320, height: 240)
        let moved = WindowControlGeometry.frameMovedToNextDisplay(
            windowFrame: window,
            screens: [WindowControlFixtures.primary, WindowControlFixtures.left]
        )
        XCTAssertEqual(moved?.width, 320)
        XCTAssertEqual(moved?.height, 240)
        XCTAssertEqual(moved?.minX ?? 0, -1280 + 128, accuracy: 0.001)
        XCTAssertEqual(moved?.minY ?? 0, 77.5, accuracy: 0.001)
    }

    func testMovesFromPrimaryToDisplayAbove() {
        let window = CGRect(x: 144, y: 87.5, width: 400, height: 300)
        let moved = WindowControlGeometry.frameMovedToNextDisplay(
            windowFrame: window,
            screens: [WindowControlFixtures.primary, WindowControlFixtures.above]
        )
        XCTAssertEqual(moved?.minX ?? 0, 144, accuracy: 0.001)
        XCTAssertEqual(moved?.minY ?? 0, 990, accuracy: 0.001)
        XCTAssertEqual(moved?.width, 400)
        XCTAssertEqual(moved?.height, 300)
    }

    func testMovesFromPrimaryToDisplayBelow() {
        let window = CGRect(x: 144, y: 87.5, width: 400, height: 300)
        let moved = WindowControlGeometry.frameMovedToNextDisplay(
            windowFrame: window,
            screens: [WindowControlFixtures.primary, WindowControlFixtures.below]
        )
        XCTAssertEqual(moved?.minX ?? 0, 192, accuracy: 0.001)
        XCTAssertEqual(moved?.minY ?? 0, -972, accuracy: 0.001)
        XCTAssertEqual(moved?.size, CGSize(width: 400, height: 300))
    }

    func testWrapsFromLastDisplayBackToPrimary() {
        let window = CGRect(x: 1632, y: 105.5, width: 400, height: 300)
        let moved = WindowControlGeometry.frameMovedToNextDisplay(
            windowFrame: window,
            screens: [WindowControlFixtures.primary, WindowControlFixtures.right]
        )
        XCTAssertEqual(moved?.minX ?? 0, 144, accuracy: 0.001)
        XCTAssertEqual(moved?.minY ?? 0, 87.5, accuracy: 0.001)
    }

    func testClampsSizeAndPositionWhenTargetVisibleFrameIsSmaller() {
        let window = CGRect(x: 1000, y: 500, width: 1400, height: 800)
        let moved = WindowControlGeometry.frameMovedToNextDisplay(
            windowFrame: window,
            screens: [WindowControlFixtures.primary, WindowControlFixtures.left]
        )
        XCTAssertEqual(moved?.width, 1280)
        XCTAssertEqual(moved?.height, 775)
        XCTAssertEqual(moved?.minX, -1280)
        XCTAssertEqual(moved?.minY, 0)
        XCTAssertEqual(moved?.maxX, 0)
        XCTAssertEqual(moved?.maxY, 775)
    }

    func testMoveUsesAccessibilityRoundTripOnLeftAndAboveDisplays() {
        let screens = [
            WindowControlFixtures.primary,
            WindowControlFixtures.left,
            WindowControlFixtures.above
        ]
        let appKit = CGRect(x: -1100, y: 80, width: 360, height: 240)
        let ax = WindowControlGeometry.axFrame(fromAppKit: appKit, primaryMaxY: 900)
        let restored = WindowControlGeometry.appKitFrame(fromAX: ax, primaryMaxY: 900)
        let moved = WindowControlGeometry.frameMovedToNextDisplay(
            windowFrame: restored,
            screens: screens
        )
        XCTAssertEqual(moved?.minY ?? 0 >= 900, true)
        let movedAX = WindowControlGeometry.axFrame(
            fromAppKit: moved ?? .zero,
            primaryMaxY: 900
        )
        XCTAssertLessThan(movedAX.origin.y, 0)
    }
}

final class WindowControlGeometrySixteenNineTests: XCTestCase {
    private let visible = WindowControlFixtures.primary.visibleFrame

    func testWideWindowKeepsHeightAndShrinksWidth() {
        let window = CGRect(x: 100, y: 100, width: 1200, height: 400)
        let result = WindowControlGeometry.sixteenNineFrame(windowFrame: window, visibleFrame: visible)
        XCTAssertEqual(result.height, 400)
        XCTAssertEqual(result.width, 711)
        XCTAssertEqual(result.midX, window.midX, accuracy: 0.001)
        XCTAssertEqual(result.midY, window.midY, accuracy: 0.001)
    }

    func testTallWindowKeepsHeightWhenWidthFits() {
        let window = CGRect(x: 200, y: 40, width: 500, height: 800)
        let result = WindowControlGeometry.sixteenNineFrame(windowFrame: window, visibleFrame: visible)
        XCTAssertEqual(result.height, 800)
        XCTAssertEqual(result.width, 1422)
        XCTAssertGreaterThanOrEqual(result.minX, visible.minX)
        XCTAssertLessThanOrEqual(result.maxX, visible.maxX)
        XCTAssertGreaterThanOrEqual(result.minY, visible.minY)
        XCTAssertLessThanOrEqual(result.maxY, visible.maxY)
    }

    func testSmallWindowGrowsToSixteenNineAroundCenter() {
        let window = CGRect(x: 600, y: 300, width: 320, height: 200)
        let result = WindowControlGeometry.sixteenNineFrame(windowFrame: window, visibleFrame: visible)
        XCTAssertEqual(result.height, 200)
        XCTAssertEqual(result.width, 356)
        XCTAssertEqual(result.midX, window.midX, accuracy: 0.001)
        XCTAssertEqual(result.midY, window.midY, accuracy: 0.001)
    }

    func testOversizedWindowClampsToVisibleFrame() {
        let window = CGRect(x: -40, y: -20, width: 2000, height: 1600)
        let result = WindowControlGeometry.sixteenNineFrame(windowFrame: window, visibleFrame: visible)
        XCTAssertEqual(result.width, 1440)
        XCTAssertEqual(result.height, 810)
        XCTAssertEqual(result.minX, visible.minX)
        XCTAssertGreaterThanOrEqual(result.minY, visible.minY)
        XCTAssertLessThanOrEqual(result.maxY, visible.maxY)
        XCTAssertLessThanOrEqual(result.maxX, visible.maxX)
    }

    func testClampsAgainstVisibleFrameWhenNearEdge() {
        let window = CGRect(x: 1300, y: 800, width: 120, height: 60)
        let result = WindowControlGeometry.sixteenNineFrame(windowFrame: window, visibleFrame: visible)
        XCTAssertEqual(result.height, 60)
        XCTAssertEqual(result.width, 107)
        XCTAssertGreaterThanOrEqual(result.minX, visible.minX)
        XCTAssertLessThanOrEqual(result.maxX, visible.maxX)
        XCTAssertGreaterThanOrEqual(result.minY, visible.minY)
        XCTAssertLessThanOrEqual(result.maxY, visible.maxY)
    }

    func testSixteenNineOnSecondaryDisplayUsesThatVisibleFrame() {
        let visible = WindowControlFixtures.right.visibleFrame
        let window = CGRect(x: 1600, y: 80, width: 640, height: 400)
        let result = WindowControlGeometry.sixteenNineFrame(windowFrame: window, visibleFrame: visible)
        XCTAssertEqual(result.height, 400)
        XCTAssertEqual(result.width, 711)
        XCTAssertGreaterThanOrEqual(result.minX, visible.minX)
        XCTAssertLessThanOrEqual(result.maxX, visible.maxX)
        XCTAssertEqual(result.midX, window.midX, accuracy: 0.001)
    }
}

final class WindowControlGeometryCenterTests: XCTestCase {
    func testCentersOnPrimaryVisibleFrame() {
        let window = CGRect(x: 100, y: 80, width: 400, height: 300)
        let visible = WindowControlFixtures.primary.visibleFrame
        let result = WindowControlGeometry.centeredFrame(windowFrame: window, visibleFrame: visible)
        XCTAssertEqual(result.size, window.size)
        XCTAssertEqual(result.midX, visible.midX, accuracy: 0.001)
        XCTAssertEqual(result.midY, visible.midY, accuracy: 0.001)
        XCTAssertLessThanOrEqual(result.maxY, visible.maxY)
    }

    func testCentersOnSecondaryDisplay() {
        let window = CGRect(x: 1500, y: 40, width: 500, height: 400)
        let visible = WindowControlFixtures.right.visibleFrame
        let result = WindowControlGeometry.centeredFrame(windowFrame: window, visibleFrame: visible)
        XCTAssertEqual(result.size, window.size)
        XCTAssertEqual(result.midX, visible.midX, accuracy: 0.001)
        XCTAssertEqual(result.midY, visible.midY, accuracy: 0.001)
        XCTAssertGreaterThanOrEqual(result.minX, visible.minX)
        XCTAssertLessThanOrEqual(result.maxX, visible.maxX)
    }

    func testCentersOnDisplayAbovePrimary() {
        let window = CGRect(x: 40, y: 940, width: 300, height: 200)
        let visible = WindowControlFixtures.above.visibleFrame
        let result = WindowControlGeometry.centeredFrame(windowFrame: window, visibleFrame: visible)
        XCTAssertEqual(result.midX, visible.midX, accuracy: 0.001)
        XCTAssertEqual(result.midY, visible.midY, accuracy: 0.001)
        XCTAssertGreaterThanOrEqual(result.minY, visible.minY)
        XCTAssertLessThanOrEqual(result.maxY, visible.maxY)
    }

    func testTallWindowKeepsSizeAndDoesNotCrossMenuBar() {
        let window = CGRect(x: 20, y: 10, width: 400, height: 900)
        let visible = WindowControlFixtures.primary.visibleFrame
        let result = WindowControlGeometry.centeredFrame(windowFrame: window, visibleFrame: visible)
        XCTAssertEqual(result.size, window.size)
        XCTAssertEqual(result.maxY, visible.maxY)
        XCTAssertEqual(result.midX, visible.midX, accuracy: 0.001)
    }
}

final class WindowControlGeometryHalfTests: XCTestCase {
    func testLeftAndRightHalvesTilePrimaryVisibleFrame() {
        let visible = WindowControlFixtures.primary.visibleFrame
        let left = WindowControlGeometry.leftHalfFrame(visibleFrame: visible)
        let right = WindowControlGeometry.rightHalfFrame(visibleFrame: visible)
        XCTAssertEqual(left.minX, visible.minX)
        XCTAssertEqual(left.minY, visible.minY)
        XCTAssertEqual(left.height, visible.height)
        XCTAssertEqual(left.width, 720)
        XCTAssertEqual(right.minX, visible.minX + 720)
        XCTAssertEqual(right.maxX, visible.maxX)
        XCTAssertEqual(right.minY, visible.minY)
        XCTAssertEqual(right.height, visible.height)
        XCTAssertEqual(left.maxX, right.minX)
        XCTAssertEqual(left.width + right.width, visible.width)
    }

    func testOddWidthGivesLeftoverPixelToRightHalf() {
        let visible = CGRect(x: 10, y: 20, width: 101, height: 50)
        let left = WindowControlGeometry.leftHalfFrame(visibleFrame: visible)
        let right = WindowControlGeometry.rightHalfFrame(visibleFrame: visible)
        XCTAssertEqual(left.width, 50)
        XCTAssertEqual(right.width, 51)
        XCTAssertEqual(left.maxX, right.minX)
        XCTAssertEqual(right.maxX, visible.maxX)
        XCTAssertGreaterThanOrEqual(left.minX, visible.minX)
        XCTAssertLessThanOrEqual(right.maxX, visible.maxX)
    }

    func testHalvesStayInsideSecondaryVisibleFrame() {
        let visible = WindowControlFixtures.right.visibleFrame
        let left = WindowControlGeometry.leftHalfFrame(visibleFrame: visible)
        let right = WindowControlGeometry.rightHalfFrame(visibleFrame: visible)
        XCTAssertEqual(left.minX, visible.minX)
        XCTAssertEqual(right.maxX, visible.maxX)
        XCTAssertEqual(left.maxY, visible.maxY)
        XCTAssertEqual(right.maxY, visible.maxY)
        XCTAssertEqual(left.width + right.width, visible.width)
        XCTAssertGreaterThanOrEqual(left.minY, visible.minY)
        XCTAssertGreaterThanOrEqual(right.minY, visible.minY)
    }

    func testHalvesOnLeftDisplayKeepNegativeOrigin() {
        let visible = WindowControlFixtures.left.visibleFrame
        let left = WindowControlGeometry.leftHalfFrame(visibleFrame: visible)
        let right = WindowControlGeometry.rightHalfFrame(visibleFrame: visible)
        XCTAssertEqual(left.minX, visible.minX)
        XCTAssertEqual(right.maxX, visible.maxX)
        XCTAssertEqual(left.width, 640)
        XCTAssertEqual(right.width, 640)
    }

    func testQuartersTilePrimaryVisibleFrame() {
        let visible = WindowControlFixtures.primary.visibleFrame
        let topLeft = WindowControlGeometry.topLeftQuarterFrame(visibleFrame: visible)
        let topRight = WindowControlGeometry.topRightQuarterFrame(visibleFrame: visible)
        let bottomLeft = WindowControlGeometry.bottomLeftQuarterFrame(visibleFrame: visible)
        let bottomRight = WindowControlGeometry.bottomRightQuarterFrame(visibleFrame: visible)
        XCTAssertEqual(topLeft.minX, visible.minX)
        XCTAssertEqual(topLeft.maxY, visible.maxY)
        XCTAssertEqual(topRight.maxX, visible.maxX)
        XCTAssertEqual(topRight.maxY, visible.maxY)
        XCTAssertEqual(bottomLeft.minX, visible.minX)
        XCTAssertEqual(bottomLeft.minY, visible.minY)
        XCTAssertEqual(bottomRight.maxX, visible.maxX)
        XCTAssertEqual(bottomRight.minY, visible.minY)
        XCTAssertEqual(topLeft.width, visible.width / 2, accuracy: 0.001)
        XCTAssertEqual(topLeft.height + bottomLeft.height, visible.height, accuracy: 0.001)
        XCTAssertEqual(topLeft.maxX, topRight.minX)
        XCTAssertEqual(bottomLeft.maxY, topLeft.minY)
    }

    func testDragZonesPreferCornersThenHalvesThenTopAndBottom() {
        let visible = WindowControlFixtures.primary.visibleFrame
        let screen = WindowControlFixtures.primary.frame
        XCTAssertEqual(
            WindowControlGeometry.dragSnapAction(
                at: CGPoint(x: visible.minX + 8, y: visible.maxY - 8),
                visibleFrame: visible,
                screenFrame: screen
            ),
            .snapTopLeftQuarter
        )
        XCTAssertEqual(
            WindowControlGeometry.dragSnapAction(
                at: CGPoint(x: visible.maxX - 8, y: visible.maxY - 8),
                visibleFrame: visible,
                screenFrame: screen
            ),
            .snapTopRightQuarter
        )
        XCTAssertEqual(
            WindowControlGeometry.dragSnapAction(
                at: CGPoint(x: visible.minX + 8, y: visible.minY + 8),
                visibleFrame: visible,
                screenFrame: screen
            ),
            .snapBottomLeftQuarter
        )
        XCTAssertEqual(
            WindowControlGeometry.dragSnapAction(
                at: CGPoint(x: visible.maxX - 8, y: visible.minY + 8),
                visibleFrame: visible,
                screenFrame: screen
            ),
            .snapBottomRightQuarter
        )
        XCTAssertEqual(
            WindowControlGeometry.dragSnapAction(
                at: CGPoint(x: visible.minX + 8, y: visible.midY),
                visibleFrame: visible,
                screenFrame: screen
            ),
            .snapLeftHalf
        )
        XCTAssertEqual(
            WindowControlGeometry.dragSnapAction(
                at: CGPoint(x: visible.maxX - 8, y: visible.midY),
                visibleFrame: visible,
                screenFrame: screen
            ),
            .snapRightHalf
        )
        XCTAssertEqual(
            WindowControlGeometry.dragSnapAction(
                at: CGPoint(x: visible.midX, y: visible.maxY - 4),
                visibleFrame: visible,
                screenFrame: screen
            ),
            .enterFullScreen
        )
        XCTAssertEqual(
            WindowControlGeometry.dragSnapAction(
                at: CGPoint(x: visible.midX, y: visible.minY + 4),
                visibleFrame: visible,
                screenFrame: screen
            ),
            .restorePreviousFrame
        )
        XCTAssertNil(
            WindowControlGeometry.dragSnapAction(
                at: CGPoint(x: visible.midX, y: visible.midY),
                visibleFrame: visible,
                screenFrame: screen
            )
        )
    }
}

private final class MockWindowControlSystem: WindowControlSystemBridging {
    var trusted = false
    private(set) var trustCheckCount = 0
    private(set) var openedSettings = false
    var layout = WindowControlScreenLayout(
        screens: [WindowControlFixtures.primary, WindowControlFixtures.right],
        primaryMaxY: WindowControlFixtures.primaryMaxY
    )
    var focusedAXFrame: CGRect?
    var fullScreen = false
    private(set) var appliedAXFrames: [CGRect] = []
    private(set) var fullScreenRequests: [Bool] = []

    var isAccessibilityTrusted: Bool {
        trustCheckCount += 1
        return trusted
    }

    func openAccessibilitySettings() {
        openedSettings = true
    }

    func currentLayout() -> WindowControlScreenLayout {
        layout
    }

    func focusedWindowFrameAX() -> CGRect? {
        focusedAXFrame
    }

    func setFocusedWindowFrameAX(_ frame: CGRect) -> Bool {
        appliedAXFrames.append(frame)
        focusedAXFrame = frame
        fullScreen = false
        return true
    }

    func focusedWindowToken() -> String? {
        focusedAXFrame == nil ? nil : "focused"
    }

    func focusedWindowIsFullScreen() -> Bool {
        fullScreen
    }

    func setFocusedWindowFullScreen(_ fullScreen: Bool) -> Bool {
        fullScreenRequests.append(fullScreen)
        self.fullScreen = fullScreen
        return true
    }
}

private final class MockWindowControlHotkey: WindowControlHotkeyRegistering {
    var onAction: ((WindowControlAction) -> Void)?
    var failures: Set<WindowControlAction> = []
    var failNextActions: Set<WindowControlAction> = []
    private(set) var registerCount = 0
    private(set) var unregisterCount = 0
    private(set) var lastRegistered: WindowControlShortcutSet?
    private(set) var registeredHistory: [WindowControlShortcutSet] = []

    @discardableResult
    func register(
        _ shortcuts: WindowControlShortcutSet,
        excluding unavailable: Set<WindowControlAction>
    ) -> Set<WindowControlAction> {
        registerCount += 1
        lastRegistered = shortcuts
        registeredHistory.append(shortcuts)
        if !failNextActions.isEmpty {
            let failed = failNextActions
            failNextActions = []
            failures = failed
            return failed
        }
        return failures
    }

    func unregister() {
        unregisterCount += 1
    }

    func press(_ action: WindowControlAction) {
        onAction?(action)
    }
}

private func makeIsolatedDefaults() -> (UserDefaults, String) {
    let suite = "window-control.\(UUID().uuidString)"
    return (UserDefaults(suiteName: suite)!, suite)
}

final class WindowControlModuleTests: XCTestCase {
    func testConformsToModuleContract() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let module = WindowControlModule(
            system: MockWindowControlSystem(),
            hotkey: MockWindowControlHotkey(),
            resizeTap: IdleWindowControlResizeTap(),
            arrowTap: IdleWindowControlArrowTap(),
            dragTap: IdleWindowControlDragTap(),
            preview: IdleWindowControlPreview(),
            defaults: defaults
        )
        XCTAssertEqual(module.id, "window-control")
        XCTAssertEqual(module.title, "Windows")
        XCTAssertEqual(module.systemImage, "macwindow.on.rectangle")
        _ = module.compactContent()
        _ = module.expandedContent()
        _ = module.settingsContent()
    }

    func testStartStopRegistersHotkeysWithoutAccessibility() {
        let system = MockWindowControlSystem()
        let hotkey = MockWindowControlHotkey()
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let module = WindowControlModule(
            system: system,
            hotkey: hotkey,
            resizeTap: IdleWindowControlResizeTap(),
            defaults: defaults
        )

        module.start()
        module.start()
        XCTAssertEqual(hotkey.registerCount, 1)
        XCTAssertEqual(hotkey.lastRegistered, .defaults)
        XCTAssertFalse(module.isAccessibilityTrusted)

        module.stop()
        module.stop()
        XCTAssertEqual(hotkey.unregisterCount, 2)
    }

    func testHotkeyDoesNothingWithoutAccessibility() {
        let system = MockWindowControlSystem()
        system.focusedAXFrame = CGRect(x: 100, y: 200, width: 400, height: 300)
        let hotkey = MockWindowControlHotkey()
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let module = WindowControlModule(
            system: system,
            hotkey: hotkey,
            resizeTap: IdleWindowControlResizeTap(),
            defaults: defaults
        )
        module.start()

        hotkey.press(.center)
        XCTAssertTrue(system.appliedAXFrames.isEmpty)
        module.stop()
    }

    func testMoveHotkeyWritesConvertedFrame() {
        let system = MockWindowControlSystem()
        system.trusted = true
        let appKit = CGRect(x: 144, y: 87.5, width: 400, height: 300)
        system.focusedAXFrame = WindowControlGeometry.axFrame(fromAppKit: appKit, primaryMaxY: 900)
        let hotkey = MockWindowControlHotkey()
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let module = WindowControlModule(
            system: system,
            hotkey: hotkey,
            resizeTap: IdleWindowControlResizeTap(),
            defaults: defaults
        )
        module.start()

        hotkey.press(.moveToNextDisplay)

        XCTAssertEqual(system.appliedAXFrames.count, 1)
        let appliedAppKit = WindowControlGeometry.appKitFrame(
            fromAX: system.appliedAXFrames[0],
            primaryMaxY: 900
        )
        XCTAssertEqual(appliedAppKit.minX, 1440 + 192, accuracy: 0.001)
        XCTAssertEqual(appliedAppKit.minY, 105.5, accuracy: 0.001)
        module.stop()
    }

    func testSixteenNineAndCenterHotkeysUseCurrentDisplay() {
        let system = MockWindowControlSystem()
        system.trusted = true
        let appKit = CGRect(x: 100, y: 80, width: 400, height: 300)
        system.focusedAXFrame = WindowControlGeometry.axFrame(fromAppKit: appKit, primaryMaxY: 900)
        let hotkey = MockWindowControlHotkey()
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let module = WindowControlModule(
            system: system,
            hotkey: hotkey,
            resizeTap: IdleWindowControlResizeTap(),
            defaults: defaults
        )
        module.start()

        hotkey.press(.forceSixteenNine)
        let sixteenNine = WindowControlGeometry.appKitFrame(
            fromAX: system.appliedAXFrames[0],
            primaryMaxY: 900
        )
        XCTAssertEqual(sixteenNine.width, 533)
        XCTAssertEqual(sixteenNine.height, 300)

        hotkey.press(.center)
        let centered = WindowControlGeometry.appKitFrame(
            fromAX: system.appliedAXFrames[1],
            primaryMaxY: 900
        )
        XCTAssertEqual(centered.midX, WindowControlFixtures.primary.visibleFrame.midX, accuracy: 0.001)
        XCTAssertEqual(centered.midY, WindowControlFixtures.primary.visibleFrame.midY, accuracy: 0.001)
        module.stop()
    }

    func testSnapHalfHotkeysFillVisibleFrameHalves() {
        let system = MockWindowControlSystem()
        system.trusted = true
        let appKit = CGRect(x: 100, y: 80, width: 400, height: 300)
        system.focusedAXFrame = WindowControlGeometry.axFrame(fromAppKit: appKit, primaryMaxY: 900)
        let hotkey = MockWindowControlHotkey()
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let module = WindowControlModule(system: system, hotkey: hotkey, defaults: defaults)
        module.start()

        hotkey.press(.snapLeftHalf)
        let left = WindowControlGeometry.appKitFrame(
            fromAX: system.appliedAXFrames[0],
            primaryMaxY: 900
        )
        let visible = WindowControlFixtures.primary.visibleFrame
        XCTAssertEqual(left.minX, visible.minX, accuracy: 0.001)
        XCTAssertEqual(left.minY, visible.minY, accuracy: 0.001)
        XCTAssertEqual(left.width, visible.width / 2, accuracy: 0.001)
        XCTAssertEqual(left.height, visible.height, accuracy: 0.001)

        hotkey.press(.snapRightHalf)
        let right = WindowControlGeometry.appKitFrame(
            fromAX: system.appliedAXFrames[1],
            primaryMaxY: 900
        )
        XCTAssertEqual(right.maxX, visible.maxX, accuracy: 0.001)
        XCTAssertEqual(right.minY, visible.minY, accuracy: 0.001)
        XCTAssertEqual(right.width, visible.width / 2, accuracy: 0.001)
        XCTAssertEqual(right.height, visible.height, accuracy: 0.001)
        module.stop()
    }

    func testSnapHalfUsesDisplayThatOwnsTheWindow() {
        let system = MockWindowControlSystem()
        system.trusted = true
        let appKit = CGRect(x: 1600, y: 80, width: 400, height: 300)
        system.focusedAXFrame = WindowControlGeometry.axFrame(fromAppKit: appKit, primaryMaxY: 900)
        let hotkey = MockWindowControlHotkey()
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let module = WindowControlModule(system: system, hotkey: hotkey, defaults: defaults)
        module.start()

        hotkey.press(.snapLeftHalf)
        let left = WindowControlGeometry.appKitFrame(
            fromAX: system.appliedAXFrames[0],
            primaryMaxY: 900
        )
        let visible = WindowControlFixtures.right.visibleFrame
        XCTAssertEqual(left.minX, visible.minX, accuracy: 0.001)
        XCTAssertEqual(left.width, visible.width / 2, accuracy: 0.001)
        XCTAssertEqual(left.height, visible.height, accuracy: 0.001)
        module.stop()
    }

    func testFillVisibleHotkeyUsesOwningDisplayVisibleFrame() {
        let system = MockWindowControlSystem()
        system.trusted = true
        let appKit = CGRect(x: 1600, y: 80, width: 400, height: 300)
        system.focusedAXFrame = WindowControlGeometry.axFrame(fromAppKit: appKit, primaryMaxY: 900)
        let hotkey = MockWindowControlHotkey()
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let module = WindowControlModule(system: system, hotkey: hotkey, defaults: defaults)
        module.start()

        hotkey.press(.enterFullScreen)
        XCTAssertEqual(system.fullScreenRequests, [true])
        module.stop()
    }

    func testSingleDisplayMoveIsNoOp() {
        let system = MockWindowControlSystem()
        system.trusted = true
        system.layout = WindowControlScreenLayout(
            screens: [WindowControlFixtures.primary],
            primaryMaxY: 900
        )
        system.focusedAXFrame = WindowControlGeometry.axFrame(
            fromAppKit: CGRect(x: 80, y: 60, width: 400, height: 300),
            primaryMaxY: 900
        )
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let module = WindowControlModule(
            system: system,
            hotkey: MockWindowControlHotkey(),
            resizeTap: IdleWindowControlResizeTap(),
            defaults: defaults
        )
        module.start()
        module.perform(.moveToNextDisplay)
        XCTAssertTrue(system.appliedAXFrames.isEmpty)
        module.stop()
    }

    func testPermissionBannerActionsStayOnMock() {
        let system = MockWindowControlSystem()
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let module = WindowControlModule(
            system: system,
            hotkey: MockWindowControlHotkey(),
            resizeTap: IdleWindowControlResizeTap(),
            defaults: defaults
        )
        module.refreshAccessibilityStatus()
        XCTAssertFalse(module.isAccessibilityTrusted)
        module.openAccessibilitySettings()
        XCTAssertTrue(system.openedSettings)

        system.trusted = true
        module.refreshAccessibilityStatus()
        XCTAssertTrue(module.isAccessibilityTrusted)
    }

    func testTrustPollRunsOnlyWhileUntrusted() {
        let system = MockWindowControlSystem()
        system.trusted = false
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let module = WindowControlModule(
            system: system,
            hotkey: MockWindowControlHotkey(),
            resizeTap: IdleWindowControlResizeTap(),
            defaults: defaults,
            trustPollInterval: 0.15
        )
        module.start()
        XCTAssertTrue(module.isAccessibilityTrustPolling)
        let untrustedChecks = system.trustCheckCount
        let polling = expectation(description: "untrusted poll")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            XCTAssertGreaterThan(system.trustCheckCount, untrustedChecks)
            polling.fulfill()
        }
        wait(for: [polling], timeout: 2)

        system.trusted = true
        module.refreshAccessibilityStatus()
        XCTAssertTrue(module.isAccessibilityTrusted)
        XCTAssertFalse(module.isAccessibilityTrustPolling)
        let trustedChecks = system.trustCheckCount
        let stopped = expectation(description: "trusted poll stopped")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            XCTAssertEqual(system.trustCheckCount, trustedChecks)
            XCTAssertFalse(module.isAccessibilityTrustPolling)
            stopped.fulfill()
        }
        wait(for: [stopped], timeout: 2)
        module.stop()
    }

    func testTrustedStartDoesNotPollAndActivationRechecksRevocation() {
        let system = MockWindowControlSystem()
        system.trusted = true
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let module = WindowControlModule(
            system: system,
            hotkey: MockWindowControlHotkey(),
            resizeTap: IdleWindowControlResizeTap(),
            defaults: defaults,
            trustPollInterval: 0.15
        )
        module.start()
        XCTAssertTrue(module.isAccessibilityTrusted)
        XCTAssertFalse(module.isAccessibilityTrustPolling)

        system.trusted = false
        NotificationCenter.default.post(name: NSApplication.didBecomeActiveNotification, object: nil)
        let revoked = expectation(description: "activation recheck")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            XCTAssertFalse(module.isAccessibilityTrusted)
            XCTAssertTrue(module.isAccessibilityTrustPolling)
            revoked.fulfill()
        }
        wait(for: [revoked], timeout: 2)
        module.stop()
        XCTAssertFalse(module.isAccessibilityTrustPolling)
    }

    func testPermissionFailureRestartsTrustPoll() {
        let system = MockWindowControlSystem()
        system.trusted = true
        let hotkey = MockWindowControlHotkey()
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let module = WindowControlModule(
            system: system,
            hotkey: hotkey,
            resizeTap: IdleWindowControlResizeTap(),
            defaults: defaults,
            trustPollInterval: 0.15
        )
        module.start()
        XCTAssertFalse(module.isAccessibilityTrustPolling)

        system.trusted = false
        hotkey.press(.center)
        XCTAssertFalse(module.isAccessibilityTrusted)
        XCTAssertTrue(module.isAccessibilityTrustPolling)
        module.stop()
    }

    func testHotkeyIDsMapToActionsAndSignatureIsUnique() {
        XCTAssertEqual(WindowControlCarbonHotkey.signature, 0x5743_544C)
        XCTAssertNotEqual(WindowControlCarbonHotkey.signature, GlobalHotkey.signature)
        XCTAssertNotEqual(WindowControlCarbonHotkey.signature, 0x4D52_4342)
        XCTAssertNotEqual(WindowControlCarbonHotkey.signature, WindowUndoCarbonHotkey.signature)
        XCTAssertEqual(WindowControlCarbonHotkey.action(for: 1), .moveToNextDisplay)
        XCTAssertEqual(WindowControlCarbonHotkey.action(for: 2), .forceSixteenNine)
        XCTAssertEqual(WindowControlCarbonHotkey.action(for: 3), .center)
        XCTAssertEqual(WindowControlCarbonHotkey.action(for: 4), .snapLeftHalf)
        XCTAssertEqual(WindowControlCarbonHotkey.action(for: 5), .snapRightHalf)
        XCTAssertEqual(WindowControlCarbonHotkey.action(for: 6), .enterFullScreen)
        XCTAssertEqual(WindowControlCarbonHotkey.action(for: 7), .restorePreviousFrame)
        XCTAssertEqual(WindowControlCarbonHotkey.hotKeyID(for: .snapLeftHalf), 4)
        XCTAssertEqual(WindowControlCarbonHotkey.hotKeyID(for: .snapRightHalf), 5)
        XCTAssertEqual(WindowControlCarbonHotkey.hotKeyID(for: .enterFullScreen), 6)
        XCTAssertEqual(WindowControlCarbonHotkey.hotKeyID(for: .restorePreviousFrame), 7)
        XCTAssertNil(WindowControlCarbonHotkey.action(for: 99))
    }
}

private final class IdleWindowControlResizeTap: WindowControlResizeTapping {
    var onEvent: ((WindowControlResizePointerEvent) -> Bool)?
    private(set) var isTapping = false

    func start() -> Bool {
        isTapping = true
        return true
    }

    func stop() {
        isTapping = false
        onEvent = nil
    }
}

final class IdleWindowControlArrowTap: WindowControlArrowTapping {
    var onEvent: ((WindowControlArrowEvent) -> Bool)?
    private(set) var isTapping = false

    func start() -> Bool {
        isTapping = true
        return true
    }

    func stop() {
        isTapping = false
        onEvent = nil
    }
}

final class IdleWindowControlDragTap: WindowControlDragSnapTapping {
    var onEvent: ((WindowControlResizePointerEvent) -> Bool)?
    private(set) var isTapping = false

    func start() -> Bool {
        isTapping = true
        return true
    }

    func stop() {
        isTapping = false
        onEvent = nil
    }
}

final class IdleWindowControlPreview: WindowControlSnapPreviewing {
    private(set) var shownFrames: [CGRect] = []
    private(set) var hideCount = 0

    func show(appKitFrame: CGRect) {
        shownFrames.append(appKitFrame)
    }

    func hide() {
        hideCount += 1
    }
}
