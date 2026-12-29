import AppKit
import Carbon
import CoreGraphics
import XCTest
@testable import MorganizerLib

private enum SnapFixtures {
    static let primaryMaxY: CGFloat = 900
    static let primary = WindowControlScreen(
        frame: CGRect(x: 0, y: 0, width: 1440, height: 900),
        visibleFrame: CGRect(x: 0, y: 0, width: 1440, height: 875)
    )
}

private final class SnapMockSystem: WindowControlSystemBridging {
    var trusted = true
    var layout = WindowControlScreenLayout(
        screens: [SnapFixtures.primary],
        primaryMaxY: SnapFixtures.primaryMaxY
    )
    var focusedAXFrame: CGRect?
    var fullScreen = false
    private(set) var appliedAXFrames: [CGRect] = []
    private(set) var fullScreenRequests: [Bool] = []

    var isAccessibilityTrusted: Bool { trusted }
    func openAccessibilitySettings() {}
    func currentLayout() -> WindowControlScreenLayout { layout }
    func focusedWindowFrameAX() -> CGRect? { focusedAXFrame }
    func setFocusedWindowFrameAX(_ frame: CGRect) -> Bool {
        appliedAXFrames.append(frame)
        focusedAXFrame = frame
        fullScreen = false
        return true
    }
    func focusedWindowToken() -> String? { focusedAXFrame == nil ? nil : "focused" }
    func focusedWindowIsFullScreen() -> Bool { fullScreen }
    func setFocusedWindowFullScreen(_ fullScreen: Bool) -> Bool {
        fullScreenRequests.append(fullScreen)
        self.fullScreen = fullScreen
        return true
    }
}

private final class SnapMockHotkey: WindowControlHotkeyRegistering {
    var onAction: ((WindowControlAction) -> Void)?
    func register(
        _ shortcuts: WindowControlShortcutSet,
        excluding unavailable: Set<WindowControlAction>
    ) -> Set<WindowControlAction> { [] }
    func unregister() {}
    func press(_ action: WindowControlAction) { onAction?(action) }
}

private func makeSnapModule(
    system: SnapMockSystem,
    hotkey: SnapMockHotkey,
    defaults: UserDefaults,
    preview: IdleWindowControlPreview = IdleWindowControlPreview()
) -> WindowControlModule {
    WindowControlModule(
        system: system,
        hotkey: hotkey,
        resizeTap: IdleSnapResizeTap(),
        arrowTap: IdleWindowControlArrowTap(),
        dragTap: IdleWindowControlDragTap(),
        preview: preview,
        defaults: defaults
    )
}

private final class IdleSnapResizeTap: WindowControlResizeTapping {
    var onEvent: ((WindowControlResizePointerEvent) -> Bool)?
    private(set) var isTapping = false
    func start() -> Bool { isTapping = true; return true }
    func stop() { isTapping = false; onEvent = nil }
}

final class WindowControlSnapRestoreTests: XCTestCase {
    func testLeftSnapUsesHalfWidthAndFullVisibleHeightThenDownRestores() {
        let system = SnapMockSystem()
        let original = CGRect(x: 120, y: 80, width: 400, height: 300)
        system.focusedAXFrame = WindowControlGeometry.axFrame(fromAppKit: original, primaryMaxY: 900)
        let hotkey = SnapMockHotkey()
        let suite = "window-control.snap.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let module = makeSnapModule(system: system, hotkey: hotkey, defaults: defaults)
        module.start()

        module.perform(.snapLeftHalf)
        let left = WindowControlGeometry.appKitFrame(fromAX: system.appliedAXFrames[0], primaryMaxY: 900)
        XCTAssertEqual(left.width, 720, accuracy: 0.001)
        XCTAssertEqual(left.height, 875, accuracy: 0.001)
        XCTAssertEqual(left.minX, 0, accuracy: 0.001)
        XCTAssertEqual(left.minY, 0, accuracy: 0.001)

        module.perform(.restorePreviousFrame)
        let restored = WindowControlGeometry.appKitFrame(fromAX: system.appliedAXFrames[1], primaryMaxY: 900)
        XCTAssertEqual(restored, original)

        module.perform(.snapRightHalf)
        let right = WindowControlGeometry.appKitFrame(fromAX: system.appliedAXFrames[2], primaryMaxY: 900)
        XCTAssertEqual(right.width, 720, accuracy: 0.001)
        XCTAssertEqual(right.height, 875, accuracy: 0.001)
        XCTAssertEqual(right.maxX, 1440, accuracy: 0.001)
        module.stop()
    }

    func testDownDoesNothingWhenWindowWasNeverSnapped() {
        let system = SnapMockSystem()
        system.focusedAXFrame = WindowControlGeometry.axFrame(
            fromAppKit: CGRect(x: 80, y: 60, width: 400, height: 300),
            primaryMaxY: 900
        )
        let suite = "window-control.snap.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let module = makeSnapModule(system: system, hotkey: SnapMockHotkey(), defaults: defaults)
        module.start()
        module.perform(.restorePreviousFrame)
        XCTAssertTrue(system.appliedAXFrames.isEmpty)
        XCTAssertTrue(system.fullScreenRequests.isEmpty)
        module.stop()
    }

    func testUpEntersFullScreenAndDownRestoresPreviousFrame() {
        let system = SnapMockSystem()
        let original = CGRect(x: 100, y: 70, width: 420, height: 280)
        system.focusedAXFrame = WindowControlGeometry.axFrame(fromAppKit: original, primaryMaxY: 900)
        let suite = "window-control.snap.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let module = makeSnapModule(system: system, hotkey: SnapMockHotkey(), defaults: defaults)
        module.start()

        module.perform(.enterFullScreen)
        XCTAssertEqual(system.fullScreenRequests, [true])
        XCTAssertTrue(system.fullScreen)

        module.perform(.restorePreviousFrame)
        XCTAssertEqual(system.fullScreenRequests, [true, false])
        let restored = WindowControlGeometry.appKitFrame(fromAX: system.appliedAXFrames.last!, primaryMaxY: 900)
        XCTAssertEqual(restored, original)
        module.stop()
    }

    func testDisabledOrClearedSnapDoesNothing() {
        let system = SnapMockSystem()
        system.focusedAXFrame = WindowControlGeometry.axFrame(
            fromAppKit: CGRect(x: 90, y: 50, width: 380, height: 260),
            primaryMaxY: 900
        )
        let suite = "window-control.snap.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let module = makeSnapModule(system: system, hotkey: SnapMockHotkey(), defaults: defaults)
        module.start()

        module.setActionEnabled(false, for: .snapLeftHalf)
        module.perform(.snapLeftHalf)
        XCTAssertTrue(system.appliedAXFrames.isEmpty)

        module.setActionEnabled(true, for: .snapLeftHalf)
        module.clearShortcut(for: .snapRightHalf)
        XCTAssertNil(module.shortcut(for: .snapRightHalf))
        XCTAssertNil(module.shortcuts.action(matching: KeyboardShortcut(
            keyCode: UInt32(kVK_RightArrow),
            modifiers: UInt32(controlKey | optionKey)
        )))
        module.setActionEnabled(false, for: .snapRightHalf)
        module.perform(.snapRightHalf)
        XCTAssertTrue(system.appliedAXFrames.isEmpty)
        module.stop()
    }

    func testClearedBindingStaysClearedAcrossReload() throws {
        let suite = "window-control.snap.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = WindowControlShortcutStore(defaults: defaults)
        var set = WindowControlShortcutSet.defaults
        set.snapLeftHalf = nil
        set.restorePreviousFrameEnabled = false
        store.save(set)

        let loaded = WindowControlShortcutStore(defaults: defaults).load()
        XCTAssertNil(loaded.snapLeftHalf)
        XCTAssertFalse(loaded.restorePreviousFrameEnabled)
        XCTAssertEqual(loaded.snapRightHalf, WindowControlShortcutSet.defaults.snapRightHalf)
    }

    func testChordWinsOverSingleArrowAndDownAloneRestores() {
        var performed: [WindowControlAction] = []
        let controller = WindowControlArrowChordController(shortcuts: .defaults)
        controller.onAction = { performed.append($0) }
        let modifiers = UInt32(controlKey | optionKey)

        XCTAssertTrue(controller.handle(.init(kind: .down, keyCode: UInt32(kVK_RightArrow), modifiers: modifiers, isRepeat: false)))
        XCTAssertTrue(controller.handle(.init(kind: .down, keyCode: UInt32(kVK_UpArrow), modifiers: modifiers, isRepeat: false)))
        XCTAssertEqual(performed, [.snapTopRightQuarter])
        XCTAssertTrue(controller.handle(.init(kind: .up, keyCode: UInt32(kVK_UpArrow), modifiers: modifiers, isRepeat: false)))
        XCTAssertTrue(controller.handle(.init(kind: .up, keyCode: UInt32(kVK_RightArrow), modifiers: modifiers, isRepeat: false)))
        XCTAssertEqual(performed, [.snapTopRightQuarter])

        performed.removeAll()
        XCTAssertTrue(controller.handle(.init(kind: .down, keyCode: UInt32(kVK_LeftArrow), modifiers: modifiers, isRepeat: false)))
        XCTAssertTrue(controller.handle(.init(kind: .up, keyCode: UInt32(kVK_LeftArrow), modifiers: modifiers, isRepeat: false)))
        XCTAssertEqual(performed, [.snapLeftHalf])

        performed.removeAll()
        XCTAssertTrue(controller.handle(.init(kind: .down, keyCode: UInt32(kVK_DownArrow), modifiers: modifiers, isRepeat: false)))
        XCTAssertTrue(controller.handle(.init(kind: .up, keyCode: UInt32(kVK_DownArrow), modifiers: modifiers, isRepeat: false)))
        XCTAssertEqual(performed, [.restorePreviousFrame])
    }

    func testShiftDragShowsPreviewAndSnapsOnRelease() {
        let system = SnapMockSystem()
        system.focusedAXFrame = WindowControlGeometry.axFrame(
            fromAppKit: CGRect(x: 200, y: 120, width: 360, height: 240),
            primaryMaxY: 900
        )
        let preview = IdleWindowControlPreview()
        let controller = WindowControlDragSnapController(
            system: system,
            preview: preview,
            shortcuts: .defaults
        )
        var snapped: [WindowControlAction] = []
        controller.onSnap = { snapped.append($0) }

        let start = WindowControlGeometry.axFrame(
            fromAppKit: CGRect(x: 400, y: 400, width: 1, height: 1),
            primaryMaxY: 900
        ).origin
        controller.handle(.init(kind: .down, locationAX: start, flags: []))
        let leftEdgeAX = CGPoint(x: 8, y: 400)
        controller.handle(.init(kind: .dragged, locationAX: leftEdgeAX, flags: .maskShift))
        XCTAssertEqual(preview.shownFrames.last?.width ?? 0, 720, accuracy: 0.001)
        XCTAssertEqual(preview.shownFrames.last?.height ?? 0, 875, accuracy: 0.001)
        controller.handle(.init(kind: .up, locationAX: leftEdgeAX, flags: .maskShift))
        XCTAssertEqual(snapped, [.snapLeftHalf])
    }

    func testDragWithoutShiftDoesNotSnap() {
        let system = SnapMockSystem()
        system.focusedAXFrame = WindowControlGeometry.axFrame(
            fromAppKit: CGRect(x: 200, y: 120, width: 360, height: 240),
            primaryMaxY: 900
        )
        let preview = IdleWindowControlPreview()
        let controller = WindowControlDragSnapController(
            system: system,
            preview: preview,
            shortcuts: .defaults
        )
        var snapped: [WindowControlAction] = []
        controller.onSnap = { snapped.append($0) }
        controller.handle(.init(kind: .down, locationAX: CGPoint(x: 400, y: 300), flags: []))
        controller.handle(.init(kind: .dragged, locationAX: CGPoint(x: 8, y: 300), flags: []))
        XCTAssertTrue(preview.shownFrames.isEmpty)
        controller.handle(.init(kind: .up, locationAX: CGPoint(x: 8, y: 300), flags: []))
        XCTAssertTrue(snapped.isEmpty)
    }

    func testQuarterDragPreviewUsesHalfWidthAndHalfHeight() {
        let visible = SnapFixtures.primary.visibleFrame
        let frame = WindowControlGeometry.previewFrame(
            for: .snapTopRightQuarter,
            visibleFrame: visible,
            screenFrame: SnapFixtures.primary.frame,
            restoreFrame: nil
        )
        XCTAssertEqual(frame?.width ?? 0, 720, accuracy: 0.001)
        XCTAssertEqual(frame?.height ?? 0, 438, accuracy: 0.001)
        XCTAssertEqual(frame?.maxX ?? 0, visible.maxX, accuracy: 0.001)
        XCTAssertEqual(frame?.maxY ?? 0, visible.maxY, accuracy: 0.001)
    }
}
