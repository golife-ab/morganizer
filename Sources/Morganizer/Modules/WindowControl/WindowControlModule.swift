import AppKit
import Combine
import Foundation
import SwiftUI

public final class WindowControlModule: MorganizerModule, ShortcutConflictProviding {
    public let id = "window-control"
    public let title = "Windows"
    public let systemImage = "macwindow.on.rectangle"
    @Published public var isEnabled = true
    public var runsOutsideExpandedIsland: Bool { true }

    @Published private(set) var isAccessibilityTrusted = false
    @Published private(set) var shortcuts = WindowControlShortcutSet.defaults
    @Published private(set) var registrationFailures: Set<WindowControlAction> = []
    @Published private(set) var symmetricResize = WindowControlSymmetricResizeSettings.defaults
    @Published private(set) var resizeTapFailed = false
    @Published private(set) var arrowTapFailed = false
    @Published private(set) var dragSnapTapFailed = false

    private let system: WindowControlSystemBridging
    private let hotkey: WindowControlHotkeyRegistering
    private let store: WindowControlShortcutStore
    private let resizeStore: WindowControlSymmetricResizeStore
    private let resizeTap: WindowControlResizeTapping
    private let resizeController: WindowControlResizeController
    private let arrowTap: WindowControlArrowTapping
    private let arrowController: WindowControlArrowChordController
    private let dragTap: WindowControlDragSnapTapping
    private let dragController: WindowControlDragSnapController
    private var restoreFrames: [String: CGRect] = [:]
    private var lastAppliedFrames: [String: CGRect] = [:]
    private var isRunning = false
    private var isRecordingShortcut = false
    private var trustPollTimer: RepeatingTimer?
    private var activationObserver: NSObjectProtocol?
    private let trustPollInterval: TimeInterval

    public init(
        system: WindowControlSystemBridging = SystemWindowControlBridge(),
        hotkey: WindowControlHotkeyRegistering = WindowControlCarbonHotkey(),
        resizeBridge: WindowControlResizeBridging = SystemWindowControlResizeBridge(),
        resizeTap: WindowControlResizeTapping = WindowControlResizeEventTap(),
        arrowTap: WindowControlArrowTapping = WindowControlArrowEventTap(),
        dragTap: WindowControlDragSnapTapping = WindowControlDragSnapEventTap(),
        preview: WindowControlSnapPreviewing = WindowControlSnapPreviewPanel(),
        defaults: UserDefaults = .standard,
        trustPollInterval: TimeInterval = 2.0
    ) {
        self.system = system
        self.hotkey = hotkey
        store = WindowControlShortcutStore(defaults: defaults)
        let loadedShortcuts = store.load()
        shortcuts = loadedShortcuts
        resizeStore = WindowControlSymmetricResizeStore(defaults: defaults)
        let loadedResize = resizeStore.load()
        symmetricResize = loadedResize
        self.resizeTap = resizeTap
        resizeController = WindowControlResizeController(
            bridge: resizeBridge,
            settings: loadedResize
        )
        self.arrowTap = arrowTap
        arrowController = WindowControlArrowChordController(shortcuts: loadedShortcuts)
        self.dragTap = dragTap
        dragController = WindowControlDragSnapController(
            system: system,
            preview: preview,
            shortcuts: loadedShortcuts
        )
        self.trustPollInterval = trustPollInterval
        hotkey.onAction = { [weak self] action in
            self?.perform(action)
        }
        resizeTap.onEvent = { [weak self] event in
            self?.resizeController.handle(event) ?? false
        }
        arrowController.onAction = { [weak self] action in
            self?.perform(action)
        }
        arrowTap.onEvent = { [weak self] event in
            self?.arrowController.handle(event) ?? false
        }
        dragController.restoreFrameProvider = { [weak self] token in
            self?.restoreFrames[token]
        }
        dragController.onSnap = { [weak self] action in
            self?.perform(action)
        }
        dragTap.onEvent = { [weak self] event in
            self?.dragController.handle(event) ?? false
        }
    }

    public func start() {
        guard !isRunning else { return }
        isRunning = true
        observeActivation()
        refreshAccessibilityStatus()
        registerHotkeysIfNeeded()
        syncTrustPoll()
        syncResizeTap()
        syncArrowTap()
        syncDragTap()
    }

    public func stop() {
        isRunning = false
        isRecordingShortcut = false
        hotkey.unregister()
        registrationFailures = []
        resizeController.cancel()
        resizeTap.stop()
        resizeTapFailed = false
        arrowController.reset()
        arrowTap.stop()
        arrowTapFailed = false
        dragController.cancel()
        dragTap.stop()
        dragSnapTapFailed = false
        stopObservingActivation()
        stopTrustPoll()
    }

    var isAccessibilityTrustPolling: Bool {
        trustPollTimer?.isValid == true
    }

    public func compactContent() -> some View {
        WindowControlCompactView(module: self)
    }

    public func expandedContent() -> some View {
        WindowControlExpandedView(module: self)
    }

    public func settingsContent() -> some View {
        WindowControlSettingsView(module: self)
    }

    func refreshAccessibilityStatus() {
        let trusted = system.isAccessibilityTrusted
        if trusted != isAccessibilityTrusted {
            isAccessibilityTrusted = trusted
        }
        syncTrustPoll()
        syncResizeTap()
        syncArrowTap()
        syncDragTap()
    }

    func openAccessibilitySettings() {
        system.openAccessibilitySettings()
        refreshAccessibilityStatus()
    }

    func shortcut(for action: WindowControlAction) -> KeyboardShortcut? {
        shortcuts[action]
    }

    func isActionEnabled(_ action: WindowControlAction) -> Bool {
        shortcuts.isEnabled(action)
    }

    func shortcutConflictTitle(for shortcut: KeyboardShortcut) -> String? {
        WindowControlAction.allCases.first { shortcuts[$0] == shortcut }?.settingsTitle
    }

    func registrationFailureMessage(for action: WindowControlAction) -> String? {
        guard registrationFailures.contains(action) else { return nil }
        return "Could not register this shortcut. It may already be in use."
    }

    func beginShortcutRecording() {
        isRecordingShortcut = true
        if isRunning {
            hotkey.unregister()
            arrowTap.stop()
        }
    }

    func endShortcutRecording() {
        guard isRecordingShortcut else { return }
        isRecordingShortcut = false
        registerHotkeysIfNeeded()
        syncArrowTap()
    }

    @discardableResult
    func applyShortcut(_ shortcut: KeyboardShortcut, for action: WindowControlAction) -> String? {
        if let message = WindowControlShortcutConflict.message(
            for: shortcut,
            assigning: action,
            in: shortcuts,
            islandToggleShortcut: store.islandToggleShortcut
        ) {
            return message
        }
        if shortcuts[action] == shortcut {
            return nil
        }

        var next = shortcuts
        next[action] = shortcut

        if isRunning && !isRecordingShortcut {
            let failures = registerHotkeys(next)
            if failures.contains(action) {
                registrationFailures = registerHotkeys(shortcuts)
                return "Could not register this shortcut. It may already be in use."
            }
            registrationFailures = failures
        }

        persist(next)
        return nil
    }

    func clearShortcut(for action: WindowControlAction) {
        var next = shortcuts
        next[action] = nil
        persist(next)
        if isRunning && !isRecordingShortcut {
            registrationFailures = registerHotkeys(next)
        }
    }

    func setActionEnabled(_ enabled: Bool, for action: WindowControlAction) {
        guard action.isSnapAction else { return }
        var next = shortcuts
        next.setEnabled(enabled, for: action)
        persist(next)
        if isRunning && !isRecordingShortcut {
            registrationFailures = registerHotkeys(next)
        }
        syncArrowTap()
        syncDragTap()
    }

    @discardableResult
    func resetShortcutsToDefaults() -> [WindowControlAction: String] {
        let (next, messages) = shortcuts.resettingToDefaults(islandToggleShortcut: store.islandToggleShortcut)
        persist(next)
        registerHotkeysIfNeeded()
        syncArrowTap()
        syncDragTap()
        return messages
    }

    func setSymmetricResizeEnabled(_ enabled: Bool) {
        var next = symmetricResize
        next.isEnabled = enabled
        applySymmetricResize(next)
    }

    func setSymmetricResizeModifier(_ modifier: WindowControlSymmetricResizeModifier) {
        var next = symmetricResize
        next.modifier = modifier
        applySymmetricResize(next)
    }

    private func applySymmetricResize(_ next: WindowControlSymmetricResizeSettings) {
        symmetricResize = next
        resizeController.settings = next
        resizeStore.save(next)
        if !next.isEnabled {
            resizeController.cancel()
        }
        syncResizeTap()
    }

    func perform(_ action: WindowControlAction) {
        refreshAccessibilityStatus()
        guard isRunning, isAccessibilityTrusted else {
            syncTrustPoll()
            return
        }
        guard shortcuts.isEnabled(action) else { return }
        guard let token = system.focusedWindowToken() ?? system.focusedWindowFrameAX().map({ _ in "focused" }) else {
            if !system.isAccessibilityTrusted {
                refreshAccessibilityStatus()
            }
            return
        }
        guard let axFrame = system.focusedWindowFrameAX() else {
            if !system.isAccessibilityTrusted {
                refreshAccessibilityStatus()
            }
            return
        }

        if action == .restorePreviousFrame {
            restore(token: token)
            return
        }

        if action.storesRestoreFrame {
            rememberRestoreFrame(token: token, currentAX: axFrame)
        }

        if action == .enterFullScreen {
            if system.focusedWindowIsFullScreen() {
                return
            }
            _ = system.setFocusedWindowFullScreen(true)
            lastAppliedFrames[token] = axFrame
            return
        }

        if system.focusedWindowIsFullScreen() {
            _ = system.setFocusedWindowFullScreen(false)
        }

        let layout = system.currentLayout()
        let appKitFrame = WindowControlGeometry.appKitFrame(
            fromAX: axFrame,
            primaryMaxY: layout.primaryMaxY
        )
        guard let nextAppKit = nextFrame(for: action, windowFrame: appKitFrame, layout: layout) else {
            return
        }
        let nextAX = WindowControlGeometry.axFrame(
            fromAppKit: nextAppKit,
            primaryMaxY: layout.primaryMaxY
        )
        _ = system.setFocusedWindowFrameAX(nextAX)
        lastAppliedFrames[token] = nextAX
    }

    private func rememberRestoreFrame(token: String, currentAX: CGRect) {
        if system.focusedWindowIsFullScreen() {
            return
        }
        if restoreFrames[token] == nil {
            restoreFrames[token] = currentAX
            return
        }
        if let last = lastAppliedFrames[token], framesApproximatelyEqual(last, currentAX) {
            return
        }
        restoreFrames[token] = currentAX
    }

    private func restore(token: String) {
        guard let frame = restoreFrames[token] else { return }
        if system.focusedWindowIsFullScreen() {
            _ = system.setFocusedWindowFullScreen(false)
        }
        _ = system.setFocusedWindowFrameAX(frame)
        lastAppliedFrames[token] = frame
    }

    private func framesApproximatelyEqual(_ lhs: CGRect, _ rhs: CGRect) -> Bool {
        abs(lhs.minX - rhs.minX) < 1.5
            && abs(lhs.minY - rhs.minY) < 1.5
            && abs(lhs.width - rhs.width) < 1.5
            && abs(lhs.height - rhs.height) < 1.5
    }

    private func persist(_ next: WindowControlShortcutSet) {
        shortcuts = next
        store.save(next)
        arrowController.shortcuts = next
        dragController.shortcuts = next
    }

    private func nextFrame(
        for action: WindowControlAction,
        windowFrame: CGRect,
        layout: WindowControlScreenLayout
    ) -> CGRect? {
        switch action {
        case .moveToNextDisplay:
            return WindowControlGeometry.frameMovedToNextDisplay(
                windowFrame: windowFrame,
                screens: layout.screens
            )
        case .forceSixteenNine:
            guard let visible = WindowControlGeometry.visibleFrame(
                for: windowFrame,
                screens: layout.screens
            ) else { return nil }
            return WindowControlGeometry.sixteenNineFrame(
                windowFrame: windowFrame,
                visibleFrame: visible
            )
        case .center:
            guard let visible = WindowControlGeometry.visibleFrame(
                for: windowFrame,
                screens: layout.screens
            ) else { return nil }
            return WindowControlGeometry.centeredFrame(
                windowFrame: windowFrame,
                visibleFrame: visible
            )
        case .snapLeftHalf:
            return visibleFrame(for: windowFrame, layout: layout).map {
                WindowControlGeometry.leftHalfFrame(visibleFrame: $0)
            }
        case .snapRightHalf:
            return visibleFrame(for: windowFrame, layout: layout).map {
                WindowControlGeometry.rightHalfFrame(visibleFrame: $0)
            }
        case .snapTopLeftQuarter:
            return visibleFrame(for: windowFrame, layout: layout).map {
                WindowControlGeometry.topLeftQuarterFrame(visibleFrame: $0)
            }
        case .snapTopRightQuarter:
            return visibleFrame(for: windowFrame, layout: layout).map {
                WindowControlGeometry.topRightQuarterFrame(visibleFrame: $0)
            }
        case .snapBottomLeftQuarter:
            return visibleFrame(for: windowFrame, layout: layout).map {
                WindowControlGeometry.bottomLeftQuarterFrame(visibleFrame: $0)
            }
        case .snapBottomRightQuarter:
            return visibleFrame(for: windowFrame, layout: layout).map {
                WindowControlGeometry.bottomRightQuarterFrame(visibleFrame: $0)
            }
        case .enterFullScreen, .restorePreviousFrame:
            return nil
        }
    }

    private func visibleFrame(for windowFrame: CGRect, layout: WindowControlScreenLayout) -> CGRect? {
        WindowControlGeometry.visibleFrame(for: windowFrame, screens: layout.screens)
    }

    private func registerHotkeysIfNeeded() {
        guard isRunning, !isRecordingShortcut else { return }
        registrationFailures = registerHotkeys(shortcuts)
    }

    private func registerHotkeys(_ shortcuts: WindowControlShortcutSet) -> Set<WindowControlAction> {
        let unavailable = shortcuts.unavailableActions(islandToggleShortcut: store.islandToggleShortcut)
        return hotkey.register(shortcuts, excluding: unavailable).union(unavailable)
    }

    private func syncResizeTap() {
        guard isRunning, !isRecordingShortcut, symmetricResize.isEnabled, system.isAccessibilityTrusted else {
            resizeController.cancel()
            if resizeTap.isTapping {
                resizeTap.stop()
                resizeTap.onEvent = { [weak self] event in
                    self?.resizeController.handle(event) ?? false
                }
            }
            if !system.isAccessibilityTrusted {
                resizeTapFailed = false
            }
            return
        }
        resizeTap.onEvent = { [weak self] event in
            self?.resizeController.handle(event) ?? false
        }
        if resizeTap.isTapping {
            resizeTapFailed = false
            return
        }
        resizeTapFailed = !resizeTap.start()
    }

    private func syncArrowTap() {
        guard isRunning, !isRecordingShortcut, system.isAccessibilityTrusted else {
            arrowController.reset()
            if arrowTap.isTapping {
                arrowTap.stop()
                arrowTap.onEvent = { [weak self] event in
                    self?.arrowController.handle(event) ?? false
                }
            }
            if !system.isAccessibilityTrusted {
                arrowTapFailed = false
            }
            return
        }
        arrowTap.onEvent = { [weak self] event in
            self?.arrowController.handle(event) ?? false
        }
        if arrowTap.isTapping {
            arrowTapFailed = false
            return
        }
        arrowTapFailed = !arrowTap.start()
    }

    private func syncDragTap() {
        guard isRunning, !isRecordingShortcut, system.isAccessibilityTrusted else {
            dragController.cancel()
            if dragTap.isTapping {
                dragTap.stop()
                dragTap.onEvent = { [weak self] event in
                    self?.dragController.handle(event) ?? false
                }
            }
            if !system.isAccessibilityTrusted {
                dragSnapTapFailed = false
            }
            return
        }
        dragTap.onEvent = { [weak self] event in
            self?.dragController.handle(event) ?? false
        }
        if dragTap.isTapping {
            dragSnapTapFailed = false
            return
        }
        dragSnapTapFailed = !dragTap.start()
    }

    private func observeActivation() {
        guard activationObserver == nil else { return }
        activationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshAccessibilityStatus()
        }
    }

    private func stopObservingActivation() {
        if let activationObserver {
            NotificationCenter.default.removeObserver(activationObserver)
        }
        activationObserver = nil
    }

    private func syncTrustPoll() {
        if isRunning && !system.isAccessibilityTrusted {
            startTrustPoll()
        } else {
            stopTrustPoll()
        }
    }

    private func startTrustPoll() {
        guard trustPollTimer == nil else { return }
        trustPollTimer = RepeatingTimer.schedule(interval: trustPollInterval) { [weak self] in
            self?.refreshAccessibilityStatus()
        }
    }

    private func stopTrustPoll() {
        trustPollTimer?.invalidate()
        trustPollTimer = nil
    }
}
