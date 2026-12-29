import CoreGraphics
import XCTest
@testable import MorganizerLib

final class WindowControlResizeHandleTests: XCTestCase {
    private let window = CGRect(x: 100, y: 200, width: 400, height: 300)

    func testDetectsEdgesAndCorners() {
        XCTAssertEqual(WindowControlResizeGeometry.handle(at: CGPoint(x: 100, y: 350), windowFrame: window), .left)
        XCTAssertEqual(WindowControlResizeGeometry.handle(at: CGPoint(x: 500, y: 350), windowFrame: window), .right)
        XCTAssertEqual(WindowControlResizeGeometry.handle(at: CGPoint(x: 300, y: 500), windowFrame: window), .top)
        XCTAssertEqual(WindowControlResizeGeometry.handle(at: CGPoint(x: 300, y: 200), windowFrame: window), .bottom)
        XCTAssertEqual(WindowControlResizeGeometry.handle(at: CGPoint(x: 100, y: 500), windowFrame: window), .topLeft)
        XCTAssertEqual(WindowControlResizeGeometry.handle(at: CGPoint(x: 500, y: 500), windowFrame: window), .topRight)
        XCTAssertEqual(WindowControlResizeGeometry.handle(at: CGPoint(x: 100, y: 200), windowFrame: window), .bottomLeft)
        XCTAssertEqual(WindowControlResizeGeometry.handle(at: CGPoint(x: 500, y: 200), windowFrame: window), .bottomRight)
    }

    func testIgnoresInteriorAndDistantPoints() {
        XCTAssertNil(WindowControlResizeGeometry.handle(at: CGPoint(x: 300, y: 350), windowFrame: window))
        XCTAssertNil(WindowControlResizeGeometry.handle(at: CGPoint(x: 40, y: 350), windowFrame: window))
    }

    func testAcceptsPointsJustOutsideTheEdge() {
        XCTAssertEqual(
            WindowControlResizeGeometry.handle(at: CGPoint(x: 94, y: 350), windowFrame: window),
            .left
        )
    }
}

final class WindowControlSymmetricResizeGeometryTests: XCTestCase {
    private let visible = CGRect(x: 0, y: 0, width: 1440, height: 875)
    private let original = CGRect(x: 400, y: 250, width: 400, height: 300)
    private let limits = WindowControlResizeLimits.fallback

    func testDraggingRightEdgeExpandsLeftByTheSameAmount() {
        let result = WindowControlResizeGeometry.symmetricFrame(
            originalFrame: original,
            handle: .right,
            mouse: CGPoint(x: 820, y: 400),
            limits: limits,
            visibleFrame: visible
        )
        XCTAssertEqual(result.width, 440)
        XCTAssertEqual(result.minX, 380)
        XCTAssertEqual(result.maxX, 820)
        XCTAssertEqual(result.midX, original.midX, accuracy: 0.001)
        XCTAssertEqual(result.height, original.height)
        XCTAssertEqual(result.midY, original.midY, accuracy: 0.001)
    }

    func testDraggingBottomEdgeExpandsTopByTheSameAmount() {
        let result = WindowControlResizeGeometry.symmetricFrame(
            originalFrame: original,
            handle: .bottom,
            mouse: CGPoint(x: 600, y: 230),
            limits: limits,
            visibleFrame: visible
        )
        XCTAssertEqual(result.height, 340)
        XCTAssertEqual(result.minY, 230)
        XCTAssertEqual(result.maxY, 570)
        XCTAssertEqual(result.midY, original.midY, accuracy: 0.001)
        XCTAssertEqual(result.width, original.width)
        XCTAssertEqual(result.midX, original.midX, accuracy: 0.001)
    }

    func testDraggingCornerUpdatesBothAxesAroundCenter() {
        let result = WindowControlResizeGeometry.symmetricFrame(
            originalFrame: original,
            handle: .bottomRight,
            mouse: CGPoint(x: 830, y: 220),
            limits: limits,
            visibleFrame: visible
        )
        XCTAssertEqual(result.width, 460)
        XCTAssertEqual(result.height, 360)
        XCTAssertEqual(result.midX, original.midX, accuracy: 0.001)
        XCTAssertEqual(result.midY, original.midY, accuracy: 0.001)
    }

    func testHonorsMinimumSize() {
        let tight = WindowControlResizeLimits(
            minSize: CGSize(width: 200, height: 160),
            maxSize: CGSize(width: 2000, height: 2000)
        )
        let result = WindowControlResizeGeometry.symmetricFrame(
            originalFrame: original,
            handle: .right,
            mouse: CGPoint(x: 610, y: 400),
            limits: tight,
            visibleFrame: visible
        )
        XCTAssertEqual(result.width, 200)
        XCTAssertEqual(result.midX, original.midX, accuracy: 0.001)
    }

    func testHonorsMaximumSize() {
        let tight = WindowControlResizeLimits(
            minSize: CGSize(width: 100, height: 100),
            maxSize: CGSize(width: 420, height: 320)
        )
        let result = WindowControlResizeGeometry.symmetricFrame(
            originalFrame: original,
            handle: .bottomRight,
            mouse: CGPoint(x: 1200, y: 20),
            limits: tight,
            visibleFrame: visible
        )
        XCTAssertEqual(result.width, 420)
        XCTAssertEqual(result.height, 320)
        XCTAssertEqual(result.midX, original.midX, accuracy: 0.001)
        XCTAssertEqual(result.midY, original.midY, accuracy: 0.001)
    }

    func testClampsToVisibleFrameWhileKeepingCenterWhenPossible() {
        let nearEdge = CGRect(x: 20, y: 40, width: 200, height: 160)
        let result = WindowControlResizeGeometry.symmetricFrame(
            originalFrame: nearEdge,
            handle: .left,
            mouse: CGPoint(x: -80, y: 120),
            limits: limits,
            visibleFrame: visible
        )
        XCTAssertGreaterThanOrEqual(result.minX, visible.minX)
        XCTAssertLessThanOrEqual(result.maxX, visible.maxX)
        XCTAssertEqual(result.midX, nearEdge.midX, accuracy: 0.001)
        XCTAssertEqual(result.width, 240, accuracy: 0.001)
    }

    func testQuartzPointRoundTrip() {
        let ax = CGPoint(x: 120, y: 80)
        let appKit = WindowControlResizeGeometry.appKitPoint(fromAX: ax, primaryMaxY: 900)
        XCTAssertEqual(appKit.y, 820)
        XCTAssertEqual(
            WindowControlResizeGeometry.axPoint(fromAppKit: appKit, primaryMaxY: 900),
            ax
        )
    }
}

final class WindowControlSymmetricResizeStoreTests: XCTestCase {
    func testDefaultsAndRoundTrip() {
        let suite = "window-control.resize.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = WindowControlSymmetricResizeStore(defaults: defaults)
        XCTAssertEqual(store.load(), .defaults)

        let custom = WindowControlSymmetricResizeSettings(isEnabled: false, modifier: .control)
        store.save(custom)
        XCTAssertEqual(WindowControlSymmetricResizeStore(defaults: defaults).load(), custom)
    }

    func testInvalidJSONFallsBackToDefaults() {
        let suite = "window-control.resize.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(Data("nope".utf8), forKey: WindowControlSymmetricResizeStore.defaultsKey)
        XCTAssertEqual(WindowControlSymmetricResizeStore(defaults: defaults).load(), .defaults)
    }
}

private final class MockResizeBridge: WindowControlResizeBridging {
    var trusted = true
    var target: WindowControlResizeTarget?
    var layout = WindowControlScreenLayout(
        screens: [
            WindowControlScreen(
                frame: CGRect(x: 0, y: 0, width: 1440, height: 900),
                visibleFrame: CGRect(x: 0, y: 0, width: 1440, height: 875)
            )
        ],
        primaryMaxY: 900
    )
    private(set) var appliedAXFrames: [CGRect] = []

    var isAccessibilityTrusted: Bool { trusted }

    func currentLayout() -> WindowControlScreenLayout { layout }

    func target(atAX point: CGPoint) -> WindowControlResizeTarget? {
        _ = point
        return target
    }

    func applyFrameAX(_ frame: CGRect) -> Bool {
        appliedAXFrames.append(frame)
        return true
    }
}

final class WindowControlResizeControllerTests: XCTestCase {
    func testOptionDragOnRightEdgeAppliesSymmetricFrame() {
        let bridge = MockResizeBridge()
        let appKit = CGRect(x: 400, y: 250, width: 400, height: 300)
        bridge.target = WindowControlResizeTarget(
            frameAX: WindowControlGeometry.axFrame(fromAppKit: appKit, primaryMaxY: 900),
            limits: .fallback
        )
        let controller = WindowControlResizeController(bridge: bridge)
        let downAX = WindowControlResizeGeometry.axPoint(
            fromAppKit: CGPoint(x: 800, y: 400),
            primaryMaxY: 900
        )
        XCTAssertFalse(
            controller.handle(
                WindowControlResizePointerEvent(kind: .down, locationAX: downAX, flags: [])
            )
        )

        let dragAX = WindowControlResizeGeometry.axPoint(
            fromAppKit: CGPoint(x: 820, y: 400),
            primaryMaxY: 900
        )
        XCTAssertTrue(
            controller.handle(
                WindowControlResizePointerEvent(
                    kind: .dragged,
                    locationAX: dragAX,
                    flags: .maskAlternate
                )
            )
        )
        XCTAssertEqual(bridge.appliedAXFrames.count, 1)
        let applied = WindowControlGeometry.appKitFrame(
            fromAX: bridge.appliedAXFrames[0],
            primaryMaxY: 900
        )
        XCTAssertEqual(applied.width, 440, accuracy: 0.001)
        XCTAssertEqual(applied.midX, appKit.midX, accuracy: 0.001)
        XCTAssertEqual(applied.minX, 380, accuracy: 0.001)
    }

    func testDragWithoutModifierDoesNotRewriteTheFrame() {
        let bridge = MockResizeBridge()
        let appKit = CGRect(x: 400, y: 250, width: 400, height: 300)
        bridge.target = WindowControlResizeTarget(
            frameAX: WindowControlGeometry.axFrame(fromAppKit: appKit, primaryMaxY: 900),
            limits: .fallback
        )
        let controller = WindowControlResizeController(bridge: bridge)
        let edge = WindowControlResizeGeometry.axPoint(
            fromAppKit: CGPoint(x: 800, y: 400),
            primaryMaxY: 900
        )
        controller.handle(WindowControlResizePointerEvent(kind: .down, locationAX: edge, flags: []))
        XCTAssertFalse(
            controller.handle(
                WindowControlResizePointerEvent(kind: .dragged, locationAX: edge, flags: [])
            )
        )
        XCTAssertTrue(bridge.appliedAXFrames.isEmpty)
    }

    func testControlModifierWorksWhenSelected() {
        let bridge = MockResizeBridge()
        let appKit = CGRect(x: 400, y: 250, width: 400, height: 300)
        bridge.target = WindowControlResizeTarget(
            frameAX: WindowControlGeometry.axFrame(fromAppKit: appKit, primaryMaxY: 900),
            limits: .fallback
        )
        let controller = WindowControlResizeController(
            bridge: bridge,
            settings: WindowControlSymmetricResizeSettings(isEnabled: true, modifier: .control)
        )
        let down = WindowControlResizeGeometry.axPoint(
            fromAppKit: CGPoint(x: 400, y: 400),
            primaryMaxY: 900
        )
        controller.handle(WindowControlResizePointerEvent(kind: .down, locationAX: down, flags: []))
        let drag = WindowControlResizeGeometry.axPoint(
            fromAppKit: CGPoint(x: 380, y: 400),
            primaryMaxY: 900
        )
        XCTAssertFalse(
            controller.handle(
                WindowControlResizePointerEvent(kind: .dragged, locationAX: drag, flags: .maskAlternate)
            )
        )
        XCTAssertTrue(
            controller.handle(
                WindowControlResizePointerEvent(kind: .dragged, locationAX: drag, flags: .maskControl)
            )
        )
        XCTAssertEqual(bridge.appliedAXFrames.count, 1)
    }

    func testDisabledSettingIgnoresResizeDrags() {
        let bridge = MockResizeBridge()
        let appKit = CGRect(x: 400, y: 250, width: 400, height: 300)
        bridge.target = WindowControlResizeTarget(
            frameAX: WindowControlGeometry.axFrame(fromAppKit: appKit, primaryMaxY: 900),
            limits: .fallback
        )
        let controller = WindowControlResizeController(
            bridge: bridge,
            settings: WindowControlSymmetricResizeSettings(isEnabled: false, modifier: .option)
        )
        let edge = WindowControlResizeGeometry.axPoint(
            fromAppKit: CGPoint(x: 800, y: 400),
            primaryMaxY: 900
        )
        controller.handle(WindowControlResizePointerEvent(kind: .down, locationAX: edge, flags: []))
        XCTAssertFalse(
            controller.handle(
                WindowControlResizePointerEvent(
                    kind: .dragged,
                    locationAX: edge,
                    flags: .maskAlternate
                )
            )
        )
        XCTAssertTrue(bridge.appliedAXFrames.isEmpty)
    }
}

private final class MockWindowControlResizeTap: WindowControlResizeTapping {
    var onEvent: ((WindowControlResizePointerEvent) -> Bool)?
    private(set) var isTapping = false
    private(set) var startCount = 0
    private(set) var stopCount = 0
    var startSucceeds = true

    func start() -> Bool {
        startCount += 1
        isTapping = startSucceeds
        return startSucceeds
    }

    func stop() {
        stopCount += 1
        isTapping = false
        onEvent = nil
    }
}

private final class InactiveResizeBridge: WindowControlResizeBridging {
    var isAccessibilityTrusted: Bool { false }
    func currentLayout() -> WindowControlScreenLayout {
        WindowControlScreenLayout(screens: [], primaryMaxY: 0)
    }
    func target(atAX point: CGPoint) -> WindowControlResizeTarget? { nil }
    func applyFrameAX(_ frame: CGRect) -> Bool { false }
}

final class WindowControlSymmetricResizeModuleTests: XCTestCase {
    func testTrustedStartLaunchesResizeTapAndStopTearsItDown() {
        let system = TrustedWindowControlSystem()
        let tap = MockWindowControlResizeTap()
        let (defaults, suite) = makeResizeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let module = WindowControlModule(
            system: system,
            hotkey: SilentWindowControlHotkey(),
            resizeBridge: InactiveResizeBridge(),
            resizeTap: tap,
            defaults: defaults
        )
        module.start()
        XCTAssertEqual(tap.startCount, 1)
        XCTAssertTrue(tap.isTapping)
        module.stop()
        XCTAssertGreaterThanOrEqual(tap.stopCount, 1)
        XCTAssertFalse(tap.isTapping)
    }

    func testDisablingSymmetricResizeStopsTheTap() {
        let system = TrustedWindowControlSystem()
        let tap = MockWindowControlResizeTap()
        let (defaults, suite) = makeResizeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let module = WindowControlModule(
            system: system,
            hotkey: SilentWindowControlHotkey(),
            resizeBridge: InactiveResizeBridge(),
            resizeTap: tap,
            defaults: defaults
        )
        module.start()
        module.setSymmetricResizeEnabled(false)
        XCTAssertFalse(module.symmetricResize.isEnabled)
        XCTAssertFalse(tap.isTapping)
        XCTAssertEqual(
            WindowControlSymmetricResizeStore(defaults: defaults).load().isEnabled,
            false
        )
        module.stop()
    }

    func testModifierPersists() {
        let (defaults, suite) = makeResizeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let module = WindowControlModule(
            system: TrustedWindowControlSystem(),
            hotkey: SilentWindowControlHotkey(),
            resizeBridge: InactiveResizeBridge(),
            resizeTap: MockWindowControlResizeTap(),
            defaults: defaults
        )
        module.setSymmetricResizeModifier(.control)
        XCTAssertEqual(module.symmetricResize.modifier, .control)
        XCTAssertEqual(
            WindowControlSymmetricResizeStore(defaults: defaults).load().modifier,
            .control
        )
    }
}

private func makeResizeDefaults() -> (UserDefaults, String) {
    let suite = "window-control.resize-module.\(UUID().uuidString)"
    return (UserDefaults(suiteName: suite)!, suite)
}

private final class TrustedWindowControlSystem: WindowControlSystemBridging {
    var isAccessibilityTrusted: Bool { true }
    func openAccessibilitySettings() {}
    func currentLayout() -> WindowControlScreenLayout {
        WindowControlScreenLayout(screens: [], primaryMaxY: 0)
    }
    func focusedWindowFrameAX() -> CGRect? { nil }
    func setFocusedWindowFrameAX(_ frame: CGRect) -> Bool { false }
}

private final class SilentWindowControlHotkey: WindowControlHotkeyRegistering {
    var onAction: ((WindowControlAction) -> Void)?
    func register(
        _ shortcuts: WindowControlShortcutSet,
        excluding unavailable: Set<WindowControlAction>
    ) -> Set<WindowControlAction> { [] }
    func unregister() {}
}
