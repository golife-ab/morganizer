import AppKit
import SwiftUI
import Observation


// MARK: - Calendar

@MainActor @Observable
final class CalendarModel {
    static let shared = CalendarModel()
    var title: String?
    var start: Date?
    var end: Date?
    var id: String?
    var location: String?
    var joinURL: URL?
    var color = Color.accentColor
    var calendarName = ""
    var connected = false
    var denied = false
    var status = "Connect Calendar to see what's next."
    /// Minutes until the next meeting, once it's within half an hour. 0 means it's starting.
    private(set) var minutesAway: Int?

    static func minutesAway(_ start: Date?, now: Date = Date()) -> Int? {
        guard let s = start?.timeIntervalSince(now), s > -120, s <= 1800 else { return nil }
        return max(0, Int((s / 60).rounded(.up)))
    }
    func tick() {
        let m = Self.minutesAway(start)
        if m != minutesAway { withAnimation(Motion.pick(Motion.morph)) { minutesAway = m } }
    }
}
