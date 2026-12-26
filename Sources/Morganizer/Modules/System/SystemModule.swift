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
    @Published private(set) var processSort: SystemProcessSort = .memory
    @Published private(set) var rankedProcesses: [SystemProcessSample] = []
    @Published private(set) var processInspectionActive = false
    @Published private(set) var metricsPanelVisible = false
    @Published private(set) var pendingForceQuit: SystemProcessSample?
    @Published private(set) var lastTerminationFailure: String?

    let keyboardCleaningDurationSeconds: Int
    let holdToUnlockDuration: TimeInterval
    let processListLimit: Int

    private let sampler: SystemMetricsSampling
    private let processSampler: SystemProcessSampling
    private let processTerminator: SystemProcessTerminating
    private let sleepAssertion: SleepAssertionControlling
    private let keyboardLock: KeyboardLocking
    private let accessibility: AccessibilityTrustChecking
    private let pollInterval: TimeInterval
    private let processPollInterval: TimeInterval
    private let selfPID: Int32
    private let workQueue = DispatchQueue(label: "se.golife.morganizer.system.metrics", qos: .utility)
    private let processQueue = DispatchQueue(label: "se.golife.morganizer.system.processes", qos: .utility)
    private let refreshLock = NSLock()
    private let processLock = NSLock()
    private var refreshInFlight = false
    private var processRefreshInFlight = false
    private var isRunning = false
    private var pollTimer: Timer?
    private var processPollTimer: Timer?
    private var cleaningTimer: Timer?
    private var holdWorkItem: DispatchWorkItem?
    private var holdStartedAt: Date?
    private var latestProcessSamples: [SystemProcessSample] = []

    public init(
        sampler: SystemMetricsSampling = DarwinSystemMetricsSampler(),
        processSampler: SystemProcessSampling = DarwinSystemProcessSampler(),
        processTerminator: SystemProcessTerminating = DarwinSystemProcessTerminator(),
        sleepAssertion: SleepAssertionControlling = SystemSleepAssertion(),
        keyboardLock: KeyboardLocking = SystemKeyboardLock(),
        accessibility: AccessibilityTrustChecking = SystemAccessibilityTrust(),
        pollInterval: TimeInterval = 2.0,
        processPollInterval: TimeInterval = 2.0,
        processListLimit: Int = 4,
        selfPID: Int32 = ProcessInfo.processInfo.processIdentifier,
        keyboardCleaningDurationSeconds: Int = 30,
        holdToUnlockDuration: TimeInterval = 1.5
    ) {
        self.sampler = sampler
        self.processSampler = processSampler
        self.processTerminator = processTerminator
        self.sleepAssertion = sleepAssertion
        self.keyboardLock = keyboardLock
        self.accessibility = accessibility
        self.pollInterval = pollInterval
        self.processPollInterval = processPollInterval
        self.processListLimit = max(1, processListLimit)
        self.selfPID = selfPID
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
        guard !isRunning else { return }
        isRunning = true
        if metricsPanelVisible {
            startMetricsPolling()
        } else {
            // Warm the CPU tick baseline so the first visible sample is a real delta.
            sampler.reset()
            refresh()
        }
    }

    public func stop() {
        isRunning = false
        stopMetricsPolling()
        refreshLock.lock()
        refreshInFlight = false
        refreshLock.unlock()
        setPreventSleepEnabled(false)
        unlockKeyboardCleaning()
        accessibilityNeeded = false
        keyboardLockFailed = false
        setSystemPanelVisible(false)
        pendingForceQuit = nil
        lastTerminationFailure = nil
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

    func setProcessSort(_ sort: SystemProcessSort) {
        processSort = sort
        publishRankedProcesses()
    }

    func setSystemPanelVisible(_ visible: Bool) {
        setMetricsPanelVisible(visible)
        setProcessInspectionVisible(visible)
    }

    func setMetricsPanelVisible(_ visible: Bool) {
        if visible {
            startMetricsPolling()
        } else {
            stopMetricsPolling()
        }
    }

    func setProcessInspectionVisible(_ visible: Bool) {
        if visible {
            startProcessInspection()
        } else {
            stopProcessInspection()
        }
    }

    func requestQuit(pid: Int32) {
        lastTerminationFailure = nil
        pendingForceQuit = nil
        guard let process = process(pid: pid), canTerminate(process) else { return }
        if !processTerminator.terminate(pid: pid, kind: .quit) {
            lastTerminationFailure = "Could not quit \(process.name)."
        }
    }

    func requestForceQuit(pid: Int32) {
        lastTerminationFailure = nil
        guard let process = process(pid: pid), canTerminate(process) else {
            pendingForceQuit = nil
            return
        }
        pendingForceQuit = process
    }

    func confirmForceQuit() {
        guard let process = pendingForceQuit else { return }
        pendingForceQuit = nil
        guard canTerminate(process) else {
            return
        }
        if !processTerminator.terminate(pid: process.pid, kind: .forceQuit) {
            lastTerminationFailure = "Could not force quit \(process.name)."
        }
    }

    func cancelForceQuit() {
        pendingForceQuit = nil
    }

    func refreshProcesses() {
        processLock.lock()
        guard processInspectionActive, !processRefreshInFlight else {
            processLock.unlock()
            return
        }
        processRefreshInFlight = true
        processLock.unlock()

        processQueue.async { [weak self] in
            guard let self else { return }
            let samples = self.processSampler.sample()
            DispatchQueue.main.async {
                defer {
                    self.processLock.lock()
                    self.processRefreshInFlight = false
                    self.processLock.unlock()
                }
                guard self.processInspectionActive else { return }
                self.latestProcessSamples = samples
                self.publishRankedProcesses()
            }
        }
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
                if self.metrics != snapshot {
                    self.metrics = snapshot
                }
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

    private func process(pid: Int32) -> SystemProcessSample? {
        latestProcessSamples.first { $0.pid == pid } ?? rankedProcesses.first { $0.pid == pid }
    }

    private func canTerminate(_ process: SystemProcessSample) -> Bool {
        !process.isProtected
            && !SystemProcessProtection.isProtected(pid: process.pid, name: process.name, selfPID: selfPID)
    }

    private func startMetricsPolling() {
        metricsPanelVisible = true
        guard isRunning, pollTimer == nil else { return }
        sampler.reset()
        refresh()
        // First sample after reset has no CPU delta; take a second reading quickly.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard let self, self.metricsPanelVisible, self.isRunning else { return }
            self.refresh()
        }
        let timer = Timer.scheduledTimer(withTimeInterval: pollInterval, repeats: true) { [weak self] _ in
            self?.refresh()
        }
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
    }

    private func stopMetricsPolling() {
        metricsPanelVisible = false
        stopMetricsTimer()
    }

    private func stopMetricsTimer() {
        pollTimer?.invalidate()
        pollTimer = nil
        refreshLock.lock()
        refreshInFlight = false
        refreshLock.unlock()
    }

    private func startProcessInspection() {
        guard processPollTimer == nil else { return }
        processInspectionActive = true
        refreshProcesses()
        let timer = Timer.scheduledTimer(withTimeInterval: processPollInterval, repeats: true) { [weak self] _ in
            self?.refreshProcesses()
        }
        RunLoop.main.add(timer, forMode: .common)
        processPollTimer = timer
    }

    private func stopProcessInspection() {
        processInspectionActive = false
        processPollTimer?.invalidate()
        processPollTimer = nil
        processLock.lock()
        processRefreshInFlight = false
        processLock.unlock()
        latestProcessSamples = []
        rankedProcesses = []
        pendingForceQuit = nil
    }

    private func publishRankedProcesses() {
        let ranked = SystemProcessListing.ranked(
            latestProcessSamples,
            by: processSort,
            limit: processListLimit
        )
        if rankedProcesses != ranked {
            rankedProcesses = ranked
        }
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
