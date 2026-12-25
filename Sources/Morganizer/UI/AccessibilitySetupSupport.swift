import AppKit
import ApplicationServices
import Foundation

/// Reads whether this process is trusted for Accessibility.
public protocol AccessibilityProcessTrustChecking: AnyObject {
    var isProcessTrusted: Bool { get }
}

/// Live `AXIsProcessTrusted()` checker. Tests inject a fake instead.
public final class SystemAccessibilityProcessTrust: AccessibilityProcessTrustChecking {
    public init() {}

    public var isProcessTrusted: Bool {
        AXIsProcessTrusted()
    }
}

public protocol AccessibilitySetupTimerCancelling: AnyObject {
    func cancel()
}

/// Schedules the visible-only Accessibility poll. Tests inject a manual scheduler.
public protocol AccessibilitySetupTimerScheduling: AnyObject {
    func scheduleRepeating(
        interval: TimeInterval,
        _ handler: @escaping () -> Void
    ) -> AccessibilitySetupTimerCancelling
}

public final class TimerAccessibilitySetupScheduler: AccessibilitySetupTimerScheduling {
    public init() {}

    public func scheduleRepeating(
        interval: TimeInterval,
        _ handler: @escaping () -> Void
    ) -> AccessibilitySetupTimerCancelling {
        let timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { _ in
            handler()
        }
        RunLoop.main.add(timer, forMode: .common)
        return TimerCanceller(timer: timer)
    }
}

private final class TimerCanceller: AccessibilitySetupTimerCancelling {
    private var timer: Timer?

    init(timer: Timer) {
        self.timer = timer
    }

    func cancel() {
        timer?.invalidate()
        timer = nil
    }
}

/// Opens System Settings and Finder. Tests inject a fake so they never touch the real UI.
public protocol AccessibilitySetupActing: AnyObject {
    func openAccessibilitySettings()
    func revealInFinder(_ url: URL)
}

public final class SystemAccessibilitySetupActions: AccessibilitySetupActing {
    public static let accessibilitySettingsURL = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
    )!

    private let workspace: NSWorkspace

    public init(workspace: NSWorkspace = .shared) {
        self.workspace = workspace
    }

    public func openAccessibilitySettings() {
        workspace.open(Self.accessibilitySettingsURL)
    }

    public func revealInFinder(_ url: URL) {
        workspace.activateFileViewerSelecting([url])
    }
}

/// Launch and explicit-open rules for the dedicated Accessibility setup window.
public enum AccessibilitySetupLaunchPolicy {
    public static func shouldPresentOnLaunch(isTrusted: Bool, dismissed: Bool) -> Bool {
        !isTrusted && !dismissed
    }
}

/// Close-button and Not Now rules for the dedicated Accessibility setup window.
public enum AccessibilitySetupClosePolicy {
    /// Closing while Accessibility is still missing counts as a dismissal, matching Not Now.
    /// Closing after permission is granted must leave the dismissed flag unchanged.
    public static func shouldPersistDismissal(isTrusted: Bool) -> Bool {
        !isTrusted
    }

    public static func applyClose(
        isTrusted: Bool,
        store: AccessibilitySetupDismissalStoring
    ) {
        if shouldPersistDismissal(isTrusted: isTrusted) {
            store.accessibilitySetupDismissed = true
        }
    }
}

/// Brings titled windows of this accessory (`LSUIElement`) app to the front and makes them key.
enum AccessoryAppWindowPresenter {
    static func present(_ window: NSWindow, floating: Bool) {
        window.hidesOnDeactivate = false
        window.collectionBehavior.insert(.moveToActiveSpace)
        window.collectionBehavior.insert(.fullScreenAuxiliary)
        window.level = floating ? .floating : .normal
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }
}

/// Persists the "Not Now" choice for the setup window.
public protocol AccessibilitySetupDismissalStoring: AnyObject {
    var accessibilitySetupDismissed: Bool { get set }
}
