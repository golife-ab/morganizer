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

private final class MockWindowControlSystem: WindowControlSystemBridging {
    var trusted = false
    private(set) var openedSettings = false
    var layout = WindowControlScreenLayout(
        screens: [WindowControlFixtures.primary, WindowControlFixtures.right],
        primaryMaxY: WindowControlFixtures.primaryMaxY
    )
    var focusedAXFrame: CGRect?
    private(set) var appliedAXFrames: [CGRect] = []

    var isAccessibilityTrusted: Bool { trusted }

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
    func register(_ shortcuts: WindowControlShortcutSet) -> Set<WindowControlAction> {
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
        let module = WindowControlModule(system: system, hotkey: hotkey, defaults: defaults)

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
        let module = WindowControlModule(system: system, hotkey: hotkey, defaults: defaults)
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
        let module = WindowControlModule(system: system, hotkey: hotkey, defaults: defaults)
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
        let module = WindowControlModule(system: system, hotkey: hotkey, defaults: defaults)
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

    func testHotkeyIDsMapToActionsAndSignatureIsUnique() {
        XCTAssertEqual(WindowControlCarbonHotkey.signature, 0x5743_544C)
        XCTAssertNotEqual(WindowControlCarbonHotkey.signature, GlobalHotkey.signature)
        XCTAssertNotEqual(WindowControlCarbonHotkey.signature, 0x4D52_4342)
        XCTAssertNotEqual(WindowControlCarbonHotkey.signature, WindowUndoCarbonHotkey.signature)
        XCTAssertEqual(WindowControlCarbonHotkey.action(for: 1), .moveToNextDisplay)
        XCTAssertEqual(WindowControlCarbonHotkey.action(for: 2), .forceSixteenNine)
        XCTAssertEqual(WindowControlCarbonHotkey.action(for: 3), .center)
        XCTAssertNil(WindowControlCarbonHotkey.action(for: 99))
    }
}
