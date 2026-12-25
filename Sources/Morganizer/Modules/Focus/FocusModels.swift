import Foundation

public struct FocusTimerPreset: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let durationSeconds: Int

    public static let catalog: [FocusTimerPreset] = [
        FocusTimerPreset(id: "pomodoro", title: "Focus 25", durationSeconds: 25 * 60),
        FocusTimerPreset(id: "short-break", title: "Break 5", durationSeconds: 5 * 60),
        FocusTimerPreset(id: "long-break", title: "Break 15", durationSeconds: 15 * 60),
        FocusTimerPreset(id: "deep", title: "Focus 50", durationSeconds: 50 * 60),
    ]

    public static let defaultPreset = catalog[0]
}

public enum FocusRunPhase: Equatable, Sendable {
    case idle
    case running
    case paused
}

public struct NextCalendarEvent: Equatable, Sendable {
    public let title: String
    public let startDate: Date

    public var isEmpty: Bool { title.isEmpty }

    public static let none = NextCalendarEvent(title: "", startDate: .distantFuture)
}

public enum FocusCalendarLoadResult: Equatable, Sendable {
    case notDetermined
    case accessDenied
    case loaded(NextCalendarEvent?)
}

public enum FocusTimeFormatting {
    public static func clockString(totalSeconds: Int) -> String {
        let clamped = max(0, totalSeconds)
        let minutes = clamped / 60
        let seconds = clamped % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
}