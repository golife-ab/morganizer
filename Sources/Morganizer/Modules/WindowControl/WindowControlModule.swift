import Combine
import Foundation
import SwiftUI

public final class WindowControlModule: MorganizerModule {
    public let id = "window-control"
    public let title = "Windows"
    public let systemImage = "macwindow.on.rectangle"
    @Published public var isEnabled = true

    @Published private(set) var isAccessibilityTrusted = false

    private let system: WindowControlSystemBridging
    private let hotkey: WindowControlHotkeyRegistering
    private var isRunning = false
    private var trustPollTimer: Timer?

    public init(
        system: WindowControlSystemBridging = SystemWindowControlBridge(),
        hotkey: WindowControlHotkeyRegistering = WindowControlCarbonHotkey()
    ) {
        self.system = system
        self.hotkey = hotkey
        hotkey.onAction = { [weak self] action in
            self?.perform(action)
        }
    }

    public func start() {
        guard !isRunning else { return }
        isRunning = true
        refreshAccessibilityStatus()
        hotkey.register()
        startTrustPoll()
    }

    public func stop() {
        isRunning = false
        hotkey.unregister()
        trustPollTimer?.invalidate()
        trustPollTimer = nil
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
        isAccessibilityTrusted = system.isAccessibilityTrusted
    }

    func openAccessibilitySettings() {
        system.openAccessibilitySettings()
        refreshAccessibilityStatus()
    }

    func perform(_ action: WindowControlAction) {
        refreshAccessibilityStatus()
        guard isRunning, isAccessibilityTrusted else { return }
        guard let axFrame = system.focusedWindowFrameAX() else { return }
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
        }
    }

    private func startTrustPoll() {
        trustPollTimer?.invalidate()
        let timer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            self?.refreshAccessibilityStatus()
        }
        RunLoop.main.add(timer, forMode: .common)
        trustPollTimer = timer
    }
}
