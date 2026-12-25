import Combine
import Foundation
import SwiftUI

public final class FocusModule: MorganizerModule {
    public let id = "focus"
    public let title = "Focus"
    public let systemImage = "timer"
    @Published public var isEnabled = true

    @Published private(set) var selectedPreset: FocusTimerPreset
    @Published private(set) var phase: FocusRunPhase = .idle
    @Published private(set) var remainingSeconds: Int
    @Published private(set) var nextEvent: NextCalendarEvent = .none
    @Published private(set) var calendarAccessDenied = false

    private let calendarProbe: FocusCalendarProviding
    private var tickTimer: Timer?
    private var calendarTimer: Timer?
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

    public func expandedContent() -> some View {
        FocusExpandedView(module: self)
    }

    public func settingsContent() -> some View {
        FocusSettingsView()
    }

    func selectPreset(_ preset: FocusTimerPreset) {
        guard selectedPreset != preset else { return }
        selectedPreset = preset
        if phase == .idle {
            remainingSeconds = preset.durationSeconds
        }
    }

    func startTimer() {
        if phase == .idle || phase == .paused {
            if phase == .idle, remainingSeconds <= 0 {
                remainingSeconds = selectedPreset.durationSeconds
            }
            phase = .running
            ensureTickTimer()
        }
    }

    func pauseTimer() {
        guard phase == .running else { return }
        phase = .paused
        stopTickTimer()
    }

    func resetTimer() {
        phase = .idle
        remainingSeconds = selectedPreset.durationSeconds
        stopTickTimer()
    }

    func refreshCalendar() {
        let now = Date()
        workQueue.async { [weak self] in
            guard let self else { return }
            self.calendarProbe.loadNextEvent(after: now) { event, denied in
                DispatchQueue.main.async {
                    self.calendarAccessDenied = denied
                    self.nextEvent = event ?? .none
                }
            }
        }
    }

    func advanceOneSecondForTesting() {
        advanceOneSecond()
    }

    private func ensureTickTimer() {
        guard tickTimer == nil else { return }
        let timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.advanceOneSecond()
        }
        RunLoop.main.add(timer, forMode: .common)
        tickTimer = timer
    }

    private func stopTickTimer() {
        tickTimer?.invalidate()
        tickTimer = nil
    }

    private func advanceOneSecond() {
        guard phase == .running else { return }
        if remainingSeconds > 0 {
            remainingSeconds -= 1
        }
        if remainingSeconds <= 0 {
            remainingSeconds = 0
            phase = .idle
            stopTickTimer()
        }
    }
}