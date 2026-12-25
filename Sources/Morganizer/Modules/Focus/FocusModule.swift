import Combine
import Foundation
import SwiftUI

public final class FocusModule: MorganizerModule {
    public let id = "focus"
    public let title = "Focus"
    public let systemImage = "timer"
    @Published public var isEnabled = true
    public var runsOutsideExpandedIsland: Bool { true }
    public var showsCompactLiveActivity: Bool { phase == .running }
    public var compactLiveActivityRank: Int { 30 }

    @Published private(set) var selectedPreset: FocusTimerPreset
    @Published private(set) var phase: FocusRunPhase = .idle
    @Published private(set) var remainingSeconds: Int
    @Published private(set) var nextEvent: NextCalendarEvent = .none
    @Published private(set) var calendarAccessDenied = false
    @Published private(set) var calendarAccessNotDetermined = true

    private let calendarProbe: FocusCalendarProviding
    private var tickTimer: Timer?
    private var calendarTimer: Timer?
    private var timerEndDate: Date?
    private let calendarPollInterval: TimeInterval
    private let workQueue = DispatchQueue(label: "se.golife.morganizer.focus.calendar", qos: .utility)

    public init(
        selectedPreset: FocusTimerPreset = .defaultPreset,
        calendarProbe: FocusCalendarProviding = FocusCalendarProbe(),
        calendarPollInterval: TimeInterval = 60
    ) {
        self.selectedPreset = selectedPreset
        self.remainingSeconds = selectedPreset.durationSeconds
        self.calendarProbe = calendarProbe
        self.calendarPollInterval = calendarPollInterval
    }

    public func start() {
        refreshCalendar()
        guard calendarTimer == nil else { return }
        let timer = Timer.scheduledTimer(withTimeInterval: calendarPollInterval, repeats: true) { [weak self] _ in
            self?.refreshCalendar()
        }
        RunLoop.main.add(timer, forMode: .common)
        calendarTimer = timer
        if phase == .running {
            ensureTickTimer()
        }
    }

    public func stop() {
        tickTimer?.invalidate()
        tickTimer = nil
        calendarTimer?.invalidate()
        calendarTimer = nil
    }

    public func compactContent() -> some View {
        FocusCompactView(module: self)
    }

    public func compactLiveLeading() -> some View {
        Image(systemName: "timer")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(MorganizerTheme.ColorToken.accent)
            .accessibilityHidden(true)
    }

    public func compactLiveTrailing() -> some View {
        FocusCompactView(module: self)
    }

    public func expandedContent() -> some View {
        FocusExpandedView(module: self)
    }

    public func settingsContent() -> some View {
        FocusSettingsView(module: self)
    }

    func selectPreset(_ preset: FocusTimerPreset) {
        guard selectedPreset != preset else { return }
        selectedPreset = preset
        if phase == .idle {
            remainingSeconds = preset.durationSeconds
            timerEndDate = nil
        }
    }

    func startTimer() {
        if phase == .idle || phase == .paused {
            if phase == .idle, remainingSeconds <= 0 {
                remainingSeconds = selectedPreset.durationSeconds
            }
            timerEndDate = Date().addingTimeInterval(TimeInterval(remainingSeconds))
            phase = .running
            syncRemainingFromEndDate()
            ensureTickTimer()
        }
    }

    func pauseTimer() {
        guard phase == .running else { return }
        syncRemainingFromEndDate()
        timerEndDate = nil
        phase = .paused
        stopTickTimer()
    }

    func resetTimer() {
        phase = .idle
        timerEndDate = nil
        remainingSeconds = selectedPreset.durationSeconds
        stopTickTimer()
    }

    func refreshCalendar() {
        let now = Date()
        workQueue.async { [weak self] in
            guard let self else { return }
            self.calendarProbe.loadNextEvent(after: now) { result in
                DispatchQueue.main.async {
                    self.applyCalendarLoadResult(result)
                }
            }
        }
    }

    func requestCalendarAccess() {
        workQueue.async { [weak self] in
            guard let self else { return }
            self.calendarProbe.requestCalendarAccess { granted in
                DispatchQueue.main.async {
                    if granted {
                        self.refreshCalendar()
                    } else {
                        self.calendarAccessDenied = true
                        self.calendarAccessNotDetermined = false
                        self.nextEvent = .none
                    }
                }
            }
        }
    }

    func advanceOneSecondForTesting() {
        advanceTimerTick()
    }

    func setTimerEndDateForTesting(_ date: Date?) {
        timerEndDate = date
    }

    private func applyCalendarLoadResult(_ result: FocusCalendarLoadResult) {
        switch result {
        case .notDetermined:
            calendarAccessDenied = false
            calendarAccessNotDetermined = true
            nextEvent = .none
        case .accessDenied:
            calendarAccessDenied = true
            calendarAccessNotDetermined = false
            nextEvent = .none
        case .loaded(let event):
            calendarAccessDenied = false
            calendarAccessNotDetermined = false
            nextEvent = event ?? .none
        }
    }

    private func ensureTickTimer() {
        guard tickTimer == nil else { return }
        let timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.advanceTimerTick()
        }
        RunLoop.main.add(timer, forMode: .common)
        tickTimer = timer
    }

    private func stopTickTimer() {
        tickTimer?.invalidate()
        tickTimer = nil
    }

    private func syncRemainingFromEndDate() {
        guard let end = timerEndDate else { return }
        remainingSeconds = max(0, Int(ceil(end.timeIntervalSinceNow)))
    }

    private func advanceTimerTick() {
        guard phase == .running, timerEndDate != nil else { return }
        syncRemainingFromEndDate()
        if remainingSeconds <= 0 {
            remainingSeconds = 0
            timerEndDate = nil
            phase = .idle
            stopTickTimer()
        }
    }
}