import AppKit
import Combine
import Foundation

/// Observable Accessibility setup session: live trust, polling, and user actions.
public final class AccessibilitySetupState: ObservableObject {
    public static let pollInterval: TimeInterval = 0.85
    public static let grantedDismissDelay: TimeInterval = 1.2

    @Published public private(set) var isTrusted: Bool
    @Published public private(set) var isPolling = false
    @Published public private(set) var isVisible = false

    public let bundle: AccessibilitySetupBundle.Resolution
    public var onBecameTrusted: (() -> Void)?

    private let trustChecker: AccessibilityProcessTrustChecking
    private let scheduler: AccessibilitySetupTimerScheduling
    private let actions: AccessibilitySetupActing
    private var timer: AccessibilitySetupTimerCancelling?

    public init(
        trustChecker: AccessibilityProcessTrustChecking = SystemAccessibilityProcessTrust(),
        scheduler: AccessibilitySetupTimerScheduling = TimerAccessibilitySetupScheduler(),
        actions: AccessibilitySetupActing = SystemAccessibilitySetupActions(),
        bundle: AccessibilitySetupBundle.Resolution = AccessibilitySetupBundle.current()
    ) {
        self.trustChecker = trustChecker
        self.scheduler = scheduler
        self.actions = actions
        self.bundle = bundle
        isTrusted = trustChecker.isProcessTrusted
    }

    public var appIcon: NSImage {
        if bundle.isAppBundle {
            return NSWorkspace.shared.icon(forFile: bundle.dragURL.path)
        }
        return NSApplication.shared.applicationIconImage
    }

    public func appear() {
        isVisible = true
        refreshTrust()
        updatePolling()
    }

    public func disappear() {
        isVisible = false
        stopPolling()
    }

    public func refreshTrust() {
        let trusted = trustChecker.isProcessTrusted
        let becameTrusted = trusted && !isTrusted
        isTrusted = trusted
        if trusted {
            stopPolling()
        } else {
            updatePolling()
        }
        if becameTrusted {
            onBecameTrusted?()
        }
    }

    public func openAccessibilitySettings() {
        actions.openAccessibilitySettings()
        refreshTrust()
    }

    public func revealInFinder() {
        actions.revealInFinder(bundle.revealURL)
    }

    private func updatePolling() {
        if isVisible && !isTrusted {
            startPolling()
        } else {
            stopPolling()
        }
    }

    private func startPolling() {
        guard timer == nil else { return }
        isPolling = true
        timer = scheduler.scheduleRepeating(interval: Self.pollInterval) { [weak self] in
            self?.refreshTrust()
        }
    }

    private func stopPolling() {
        timer?.cancel()
        timer = nil
        isPolling = false
    }
}
