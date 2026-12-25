import Foundation
import SwiftUI

public final class SystemModule: MorganizerModule {
    public let id = "system"
    public let title = "System"
    public let systemImage = "gauge.with.dots.needle.67percent"
    @Published public var isEnabled = true
    public var runsOutsideExpandedIsland: Bool { true }
    public var showsCompactLiveActivity: Bool { preventSleepEnabled || keyboardCleaningActive }
    public var compactLiveActivityRank: Int { 10 }

    @Published private(set) var metrics = SystemMetricsSnapshot.idle
    @Published private(set) var preventSleepEnabled = false
    @Published private(set) var keyboardCleaningActive = false
    @Published private(set) var keyboardCleaningRemainingSeconds = 0
    @Published private(set) var accessibilityNeeded = false
    @Published private(set) var keyboardLockFailed = false
    @Published private(set) var holdUnlockProgress: Double = 0

    let keyboardCleaningDurationSeconds: Int
    let holdToUnlockDuration: TimeInterval

    private let sampler: SystemMetricsSampling
    private let sleepAssertion: SleepAssertionControlling
    private let keyboardLock: KeyboardLocking
    private let accessibility: AccessibilityTrustChecking
    private let pollInterval: TimeInterval
    private let workQueue = DispatchQueue(label: "se.golife.morganizer.system.metrics", qos: .utility)
    private let refreshLock = NSLock()
    private var refreshInFlight = false
    private var isRunning = false
    private var pollTimer: Timer?
    private var cleaningTimer: Timer?
    private var holdWorkItem: DispatchWorkItem?
    private var holdStartedAt: Date?

    public init(
        sampler: SystemMetricsSampling = DarwinSystemMetricsSampler(),
        sleepAssertion: SleepAssertionControlling = SystemSleepAssertion(),
        keyboardLock: KeyboardLocking = SystemKeyboardLock(),
        accessibility: AccessibilityTrustChecking = SystemAccessibilityTrust(),
        pollInterval: TimeInterval = 1.0,
        keyboardCleaningDurationSeconds: Int = 30,
        holdToUnlockDuration: TimeInterval = 1.5
    ) {
        self.sampler = sampler
        self.sleepAssertion = sleepAssertion
        self.keyboardLock = keyboardLock
        self.accessibility = accessibility
        self.pollInterval = pollInterval
        self.keyboardCleaningDurationSeconds = max(1, keyboardCleaningDurationSeconds)
        self.holdToUnlockDuration = max(0.2, holdToUnlockDuration)
    }

    public var showsCompactStatus: Bool {
        preventSleepEnabled || keyboardCleaningActive
    }

    public var compactStatusText: String? {
        SystemMetricsFormatting.compactStatus(
            preventSleepEnabled: preventSleepEnabled,
            keyboardCleaningActive: keyboardCleaningActive,
            keyboardCleaningRemainingSeconds: keyboardCleaningRemainingSeconds
        )
    }

    public func start() {
        guard pollTimer == nil else { return }
        isRunning = true
        refresh()
        let timer = Timer.scheduledTimer(withTimeInterval: pollInterval, repeats: true) { [weak self] _ in
            self?.refresh()
        }
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
    }

    public func stop() {
        isRunning = false
        pollTimer?.invalidate()
        pollTimer = nil
        refreshLock.lock()
        refreshInFlight = false
        refreshLock.unlock()
        setPreventSleepEnabled(false)
        unlockKeyboardCleaning()
        accessibilityNeeded = false
        keyboardLockFailed = false
    }

    public func compactContent() -> some View {
        SystemCompactView(module: self)
    }

    public func compactLiveLeading() -> some View {
        SystemCompactLiveLeading(module: self)
    }

    public func compactLiveTrailing() -> some View {
        SystemCompactLiveTrailing(module: self)
    }

    public func expandedContent() -> some View {
        SystemExpandedView(module: self)
    }

    public func settingsContent() -> some View {
        SystemSettingsView()
    }

    func refresh() {
        refreshLock.lock()
        guard !refreshInFlight else {
            refreshLock.unlock()
            return
        }
        refreshInFlight = true
        refreshLock.unlock()

        workQueue.async { [weak self] in
            guard let self else { return }
            let snapshot = self.sampler.sample()
            DispatchQueue.main.async {
                defer {
                    self.refreshLock.lock()
                    self.refreshInFlight = false
                    self.refreshLock.unlock()
                }
                guard self.isRunning else { return }
                self.metrics = snapshot
            }
        }
    }

    func setPreventSleepEnabled(_ enabled: Bool) {
        if enabled {
            if sleepAssertion.acquirePreventDisplaySleep() {
                preventSleepEnabled = true
            } else {
                preventSleepEnabled = false
            }
        } else {
            sleepAssertion.releasePreventDisplaySleep()
            preventSleepEnabled = false
        }
    }

    func togglePreventSleep() {
        setPreventSleepEnabled(!preventSleepEnabled)
    }

    func setKeyboardCleaningEnabled(_ enabled: Bool) {
        if enabled {
            startKeyboardCleaning()
        } else {
            unlockKeyboardCleaning()
        }
    }

    func toggleKeyboardCleaning() {
        setKeyboardCleaningEnabled(!keyboardCleaningActive)
    }

    func requestAccessibilityAccess() {
        let granted = accessibility.promptIfNeeded()
        if granted || accessibility.isTrusted {
            accessibilityNeeded = false
            startKeyboardCleaning()
        } else {
            accessibilityNeeded = true
        }
    }

    func unlockKeyboardCleaning() {
        cancelHoldToUnlock()
        cleaningTimer?.invalidate()
        cleaningTimer = nil
        keyboardLock.stopLocking()
        keyboardCleaningActive = false
        keyboardCleaningRemainingSeconds = 0
        holdUnlockProgress = 0
    }

    func beginHoldToUnlock() {
        guard keyboardCleaningActive else { return }
        cancelHoldToUnlock()
        holdStartedAt = Date()
        holdUnlockProgress = 0
        let work = DispatchWorkItem { [weak self] in
            self?.unlockKeyboardCleaning()
        }
        holdWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + holdToUnlockDuration, execute: work)
        scheduleHoldProgress()
    }

    func cancelHoldToUnlock() {
        holdWorkItem?.cancel()
        holdWorkItem = nil
        holdStartedAt = nil
        holdUnlockProgress = 0
    }

    func advanceKeyboardCleaningSecondForTesting() {
        tickKeyboardCleaning()
    }

    func completeHoldToUnlockForTesting() {
        unlockKeyboardCleaning()
    }

    private func startKeyboardCleaning() {
        keyboardLockFailed = false
        guard accessibility.isTrusted else {
            accessibilityNeeded = true
            _ = accessibility.promptIfNeeded()
            keyboardCleaningActive = false
            return
        }
        accessibilityNeeded = false
        guard keyboardLock.startLocking() else {
            keyboardLockFailed = true
            keyboardCleaningActive = false
            keyboardLock.stopLocking()
            return
        }
        keyboardCleaningActive = true
        keyboardCleaningRemainingSeconds = keyboardCleaningDurationSeconds
        ensureCleaningTimer()
    }

    private func ensureCleaningTimer() {
        guard cleaningTimer == nil else { return }
        let timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.tickKeyboardCleaning()
        }
        RunLoop.main.add(timer, forMode: .common)
        cleaningTimer = timer
    }

    private func tickKeyboardCleaning() {
        guard keyboardCleaningActive else { return }
        if !accessibility.isTrusted {
            unlockKeyboardCleaning()
            accessibilityNeeded = true
            return
        }
        keyboardCleaningRemainingSeconds = max(0, keyboardCleaningRemainingSeconds - 1)
        if keyboardCleaningRemainingSeconds <= 0 {
            unlockKeyboardCleaning()
        }
    }

    private func scheduleHoldProgress() {
        guard let started = holdStartedAt, keyboardCleaningActive else { return }
        let elapsed = Date().timeIntervalSince(started)
        holdUnlockProgress = min(1, elapsed / holdToUnlockDuration)
        guard holdUnlockProgress < 1 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            self?.scheduleHoldProgress()
        }
    }
}
