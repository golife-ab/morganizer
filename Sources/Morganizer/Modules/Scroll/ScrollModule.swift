import Combine
import Foundation
import SwiftUI

public final class ScrollModule: MorganizerModule {
    public let id = "scroll"
    public let title = "Scroll"
    public let systemImage = "computermouse"
    @Published public var isEnabled = true
    public var runsOutsideExpandedIsland: Bool { true }

    public static let invertMouseDefaultsKey = "se.golife.morganizer.module.scroll.invertMouse"

    @Published public var invertMouseScroll: Bool {
        didSet {
            defaults.set(invertMouseScroll, forKey: Self.invertMouseDefaultsKey)
            syncTap()
        }
    }

    @Published private(set) var accessibilityNeeded = false
    @Published private(set) var tapFailed = false

    private let tap: ScrollEventTapping
    private let accessibility: ScrollAccessibilityTrustChecking
    private let defaults: UserDefaults
    private var isRunning = false
    private var trustPollTimer: Timer?

    public init(
        tap: ScrollEventTapping = ScrollWheelEventTap(),
        accessibility: ScrollAccessibilityTrustChecking = ScrollAccessibilityTrust(),
        defaults: UserDefaults = .standard
    ) {
        self.tap = tap
        self.accessibility = accessibility
        self.defaults = defaults
        invertMouseScroll = defaults.object(forKey: Self.invertMouseDefaultsKey) as? Bool ?? false
    }

    public func start() {
        guard !isRunning else { return }
        isRunning = true
        syncTap()
    }

    public func stop() {
        isRunning = false
        stopTrustPoll()
        tap.stop()
        accessibilityNeeded = false
        tapFailed = false
    }

    public func compactContent() -> some View {
        ScrollCompactView(module: self)
    }

    public func expandedContent() -> some View {
        ScrollExpandedView(module: self)
    }

    public func settingsContent() -> some View {
        ScrollSettingsView(module: self)
    }

    func setInvertMouseScroll(_ enabled: Bool) {
        if invertMouseScroll != enabled {
            invertMouseScroll = enabled
        } else {
            syncTap()
        }
    }

    func refreshAccessibilityStatus() {
        if accessibility.isTrusted {
            accessibilityNeeded = false
            if isRunning, invertMouseScroll, !tap.isTapping {
                startTapIfPossible()
            }
        } else if invertMouseScroll {
            accessibilityNeeded = true
        }
    }

    func requestAccessibilityAccess() {
        let granted = accessibility.promptIfNeeded()
        if granted || accessibility.isTrusted {
            accessibilityNeeded = false
            syncTap()
        } else {
            accessibilityNeeded = invertMouseScroll
        }
    }

    private func syncTap() {
        guard isRunning else {
            tap.stop()
            stopTrustPoll()
            return
        }
        if invertMouseScroll {
            startTapIfPossible()
        } else {
            tap.stop()
            accessibilityNeeded = false
            tapFailed = false
            stopTrustPoll()
        }
    }

    private func startTapIfPossible() {
        tapFailed = false
        guard accessibility.isTrusted else {
            tap.stop()
            accessibilityNeeded = true
            _ = accessibility.promptIfNeeded()
            startTrustPoll()
            return
        }
        accessibilityNeeded = false
        stopTrustPoll()
        guard tap.start() else {
            tapFailed = true
            tap.stop()
            return
        }
    }

    private func startTrustPoll() {
        guard trustPollTimer == nil else { return }
        let timer = Timer.scheduledTimer(withTimeInterval: 0.85, repeats: true) { [weak self] _ in
            self?.refreshAccessibilityStatus()
        }
        RunLoop.main.add(timer, forMode: .common)
        trustPollTimer = timer
    }

    private func stopTrustPoll() {
        trustPollTimer?.invalidate()
        trustPollTimer = nil
    }
}
