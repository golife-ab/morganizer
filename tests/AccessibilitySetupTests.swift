import AppKit
import XCTest
@testable import MorganizerLib

private final class FakeProcessTrust: AccessibilityProcessTrustChecking {
    var isProcessTrusted = false
}

private final class FakeSetupActions: AccessibilitySetupActing {
    private(set) var openSettingsCount = 0
    private(set) var revealedURLs: [URL] = []

    func openAccessibilitySettings() {
        openSettingsCount += 1
    }

    func revealInFinder(_ url: URL) {
        revealedURLs.append(url)
    }
}

private final class FakeTimerToken: AccessibilitySetupTimerCancelling {
    private(set) var cancelCount = 0
    var onCancel: (() -> Void)?

    func cancel() {
        cancelCount += 1
        onCancel?()
    }
}

private final class FakeSetupScheduler: AccessibilitySetupTimerScheduling {
    private(set) var scheduledInterval: TimeInterval?
    private(set) var scheduleCount = 0
    private(set) var lastToken: FakeTimerToken?
    private var handler: (() -> Void)?

    var isScheduled: Bool { handler != nil }

    func scheduleRepeating(
        interval: TimeInterval,
        _ handler: @escaping () -> Void
    ) -> AccessibilitySetupTimerCancelling {
        scheduleCount += 1
        scheduledInterval = interval
        self.handler = handler
        let token = FakeTimerToken()
        token.onCancel = { [weak self] in
            self?.handler = nil
        }
        lastToken = token
        return token
    }

    func fire() {
        handler?()
    }
}

private final class FakeDismissalStore: AccessibilitySetupDismissalStoring {
    var accessibilitySetupDismissed = false
}

final class AccessibilitySetupTests: XCTestCase {
    func testResolveAppBundleURL() {
        let bundleURL = URL(fileURLWithPath: "/Applications/Morganizer.app", isDirectory: true)
        let executableURL = URL(fileURLWithPath: "/Applications/Morganizer.app/Contents/MacOS/Morganizer")
        let resolution = AccessibilitySetupBundle.resolve(
            bundleURL: bundleURL,
            executableURL: executableURL
        )

        XCTAssertTrue(resolution.isAppBundle)
        XCTAssertTrue(resolution.canDragToAccessibilityList)
        XCTAssertEqual(resolution.dragURL, bundleURL.standardizedFileURL)
        XCTAssertEqual(resolution.revealURL, bundleURL.standardizedFileURL)
    }

    func testResolveBareExecutableURL() {
        let bundleURL = URL(fileURLWithPath: "/tmp/morganizer/.build/debug", isDirectory: true)
        let executableURL = URL(fileURLWithPath: "/tmp/morganizer/.build/debug/Morganizer")
        let resolution = AccessibilitySetupBundle.resolve(
            bundleURL: bundleURL,
            executableURL: executableURL
        )

        XCTAssertFalse(resolution.isAppBundle)
        XCTAssertFalse(resolution.canDragToAccessibilityList)
        XCTAssertEqual(resolution.dragURL, executableURL.standardizedFileURL)
        XCTAssertEqual(resolution.revealURL, executableURL.standardizedFileURL)
    }

    func testResolveFallsBackToBundleURLWhenExecutableMissing() {
        let bundleURL = URL(fileURLWithPath: "/tmp/morganizer/.build/debug", isDirectory: true)
        let resolution = AccessibilitySetupBundle.resolve(bundleURL: bundleURL, executableURL: nil)

        XCTAssertFalse(resolution.isAppBundle)
        XCTAssertEqual(resolution.revealURL, bundleURL.standardizedFileURL)
    }

    func testUntrustedToTrustedStopsPollingAndCompletes() {
        let trust = FakeProcessTrust()
        let scheduler = FakeSetupScheduler()
        let actions = FakeSetupActions()
        let bundle = AccessibilitySetupBundle.resolve(
            bundleURL: URL(fileURLWithPath: "/Applications/Morganizer.app"),
            executableURL: nil
        )
        let state = AccessibilitySetupState(
            trustChecker: trust,
            scheduler: scheduler,
            actions: actions,
            bundle: bundle
        )
        var completionCount = 0
        state.onBecameTrusted = { completionCount += 1 }

        state.appear()
        XCTAssertFalse(state.isTrusted)
        XCTAssertTrue(state.isPolling)
        XCTAssertEqual(scheduler.scheduleCount, 1)
        XCTAssertEqual(scheduler.scheduledInterval, AccessibilitySetupState.pollInterval)

        scheduler.fire()
        XCTAssertFalse(state.isTrusted)
        XCTAssertTrue(state.isPolling)
        XCTAssertEqual(completionCount, 0)

        trust.isProcessTrusted = true
        scheduler.fire()
        XCTAssertTrue(state.isTrusted)
        XCTAssertFalse(state.isPolling)
        XCTAssertFalse(scheduler.isScheduled)
        XCTAssertEqual(completionCount, 1)
        XCTAssertEqual(scheduler.lastToken?.cancelCount, 1)

        scheduler.fire()
        XCTAssertEqual(completionCount, 1)
        XCTAssertEqual(actions.openSettingsCount, 0)
    }

    func testDisappearStopsPolling() {
        let trust = FakeProcessTrust()
        let scheduler = FakeSetupScheduler()
        let state = AccessibilitySetupState(
            trustChecker: trust,
            scheduler: scheduler,
            actions: FakeSetupActions(),
            bundle: AccessibilitySetupBundle.resolve(
                bundleURL: URL(fileURLWithPath: "/Applications/Morganizer.app"),
                executableURL: nil
            )
        )

        state.appear()
        XCTAssertTrue(state.isPolling)
        state.disappear()
        XCTAssertFalse(state.isPolling)
        XCTAssertFalse(state.isVisible)
        XCTAssertFalse(scheduler.isScheduled)
    }

    func testAlreadyTrustedDoesNotPoll() {
        let trust = FakeProcessTrust()
        trust.isProcessTrusted = true
        let scheduler = FakeSetupScheduler()
        let state = AccessibilitySetupState(
            trustChecker: trust,
            scheduler: scheduler,
            actions: FakeSetupActions(),
            bundle: AccessibilitySetupBundle.resolve(
                bundleURL: URL(fileURLWithPath: "/Applications/Morganizer.app"),
                executableURL: nil
            )
        )

        state.appear()
        XCTAssertTrue(state.isTrusted)
        XCTAssertFalse(state.isPolling)
        XCTAssertEqual(scheduler.scheduleCount, 0)
    }

    func testNotNowPersistsDismissal() {
        let suiteName = "morganizer.tests.accessibility.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = SettingsStore(defaults: defaults)
        XCTAssertFalse(store.accessibilitySetupDismissed)
        store.dismissAccessibilitySetup()
        XCTAssertTrue(store.accessibilitySetupDismissed)
        XCTAssertTrue(defaults.bool(forKey: "se.golife.morganizer.accessibilitySetupDismissed"))

        let reloaded = SettingsStore(defaults: defaults)
        XCTAssertTrue(reloaded.accessibilitySetupDismissed)
        XCTAssertFalse(
            AccessibilitySetupLaunchPolicy.shouldPresentOnLaunch(
                isTrusted: false,
                dismissed: reloaded.accessibilitySetupDismissed
            )
        )
    }

    func testExplicitSetupResetsDismissal() {
        let store = FakeDismissalStore()
        store.accessibilitySetupDismissed = true

        store.accessibilitySetupDismissed = false
        XCTAssertFalse(store.accessibilitySetupDismissed)
        XCTAssertTrue(
            AccessibilitySetupLaunchPolicy.shouldPresentOnLaunch(
                isTrusted: false,
                dismissed: store.accessibilitySetupDismissed
            )
        )
    }

    func testLaunchPolicySkipsWhenTrustedOrDismissed() {
        XCTAssertTrue(
            AccessibilitySetupLaunchPolicy.shouldPresentOnLaunch(isTrusted: false, dismissed: false)
        )
        XCTAssertFalse(
            AccessibilitySetupLaunchPolicy.shouldPresentOnLaunch(isTrusted: true, dismissed: false)
        )
        XCTAssertFalse(
            AccessibilitySetupLaunchPolicy.shouldPresentOnLaunch(isTrusted: false, dismissed: true)
        )
        XCTAssertFalse(
            AccessibilitySetupLaunchPolicy.shouldPresentOnLaunch(isTrusted: true, dismissed: true)
        )
    }

    func testCloseWithoutPermissionPersistsDismissal() {
        let store = FakeDismissalStore()
        XCTAssertTrue(AccessibilitySetupClosePolicy.shouldPersistDismissal(isTrusted: false))
        AccessibilitySetupClosePolicy.applyClose(isTrusted: false, store: store)
        XCTAssertTrue(store.accessibilitySetupDismissed)
        XCTAssertFalse(
            AccessibilitySetupLaunchPolicy.shouldPresentOnLaunch(
                isTrusted: false,
                dismissed: store.accessibilitySetupDismissed
            )
        )
    }

    func testCloseAfterGrantDoesNotPersistDismissal() {
        let store = FakeDismissalStore()
        XCTAssertFalse(AccessibilitySetupClosePolicy.shouldPersistDismissal(isTrusted: true))
        AccessibilitySetupClosePolicy.applyClose(isTrusted: true, store: store)
        XCTAssertFalse(store.accessibilitySetupDismissed)
        XCTAssertTrue(
            AccessibilitySetupLaunchPolicy.shouldPresentOnLaunch(
                isTrusted: false,
                dismissed: store.accessibilitySetupDismissed
            )
        )
    }

    func testCloseAfterGrantLeavesExistingDismissalUnchanged() {
        let store = FakeDismissalStore()
        store.accessibilitySetupDismissed = true
        AccessibilitySetupClosePolicy.applyClose(isTrusted: true, store: store)
        XCTAssertTrue(store.accessibilitySetupDismissed)
    }

    func testDragSourceMaskAllowsCopyAndGeneric() {
        XCTAssertEqual(AccessibilityAppDragOperation.sourceMask, [.copy, .generic])
    }

    func testNSURLPasteboardWriterProvidesFileURLAndFilenames() {
        let url = URL(fileURLWithPath: "/Applications/Morganizer.app", isDirectory: true)
        let writer = AccessibilityAppPasteboard.writer(for: url)
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("morganizer.tests.ax.\(UUID().uuidString)"))
        pasteboard.clearContents()
        defer { pasteboard.releaseGlobally() }

        XCTAssertTrue(pasteboard.writeObjects([writer]))
        let writtenFileURL = pasteboard.string(forType: .fileURL)
            ?? pasteboard.string(forType: AccessibilityAppPasteboard.fileURLType)
        XCTAssertEqual(
            writtenFileURL.flatMap(URL.init(string:))?.standardizedFileURL.path,
            url.standardizedFileURL.path
        )
        XCTAssertEqual(
            pasteboard.string(forType: AccessibilityAppPasteboard.fileURLType)
                .flatMap(URL.init(string:))?.standardizedFileURL.path,
            url.standardizedFileURL.path
        )
        let filenames = pasteboard.propertyList(
            forType: AccessibilityAppPasteboard.filenamesType
        ) as? [String]
        XCTAssertEqual(filenames, [url.standardizedFileURL.path])
    }

    func testOpenSettingsAndRevealUseInjectedActions() {
        let actions = FakeSetupActions()
        let bundleURL = URL(fileURLWithPath: "/Applications/Morganizer.app")
        let state = AccessibilitySetupState(
            trustChecker: FakeProcessTrust(),
            scheduler: FakeSetupScheduler(),
            actions: actions,
            bundle: AccessibilitySetupBundle.resolve(bundleURL: bundleURL, executableURL: nil)
        )

        state.openAccessibilitySettings()
        state.revealInFinder()
        XCTAssertEqual(actions.openSettingsCount, 1)
        XCTAssertEqual(actions.revealedURLs, [bundleURL.standardizedFileURL])
    }
}
