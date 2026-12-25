import AppKit
import SwiftUI
import CoreAudio
import IOKit.ps
@preconcurrency import EventKit

// MARK: - Calendar

private final class CalendarQueryStore: @unchecked Sendable { let store = EKEventStore() }

@MainActor
final class CalendarEngine {
    static let shared = CalendarEngine()
    private let store = EKEventStore()
    private let queryStore = CalendarQueryStore()
    private let queue = DispatchQueue(label: "morganizer.calendar", qos: .utility)
    private var timer: Timer?
    private var observer: NSObjectProtocol?
    private var loading = false
    private var requesting = false

    func start() {
        observer = NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: nil, queue: .main) { _ in
            Task { @MainActor in CalendarEngine.shared.refresh() }
        }
        refresh()
        let t = Timer(timeInterval: 60, repeats: true) { _ in Task { @MainActor in CalendarEngine.shared.refresh() } }
        t.tolerance = 10
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func refresh() {
        let model = CalendarModel.shared
        guard P.showCalendar else { clear(); model.status = "Up Next is turned off."; return }
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess, .authorized:
            model.connected = true; model.denied = false; load()
        case .notDetermined:
            clear(); model.connected = false; model.status = "Calendar isn't connected yet."
        default:
            clear(); model.connected = false; model.denied = true; model.status = "Calendar access is off in System Settings."
        }
    }

    /// A Google, Outlook or other account added to the Mac shares its calendars with every app that may
    /// read them, so the sign-in stays between macOS and Google. Morganizer never sees it.
    static func addAccount() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Internet-Accounts-Settings.extension") { NSWorkspace.shared.open(url) }
    }

    func connect() {
        guard !requesting else { return }
        requesting = true
        CalendarModel.shared.status = "Waiting for permission…"
        store.requestFullAccessToEvents { granted, _ in
            Task { @MainActor in
                CalendarEngine.shared.requesting = false
                if !granted { CalendarModel.shared.denied = true }
                CalendarEngine.shared.refresh()
            }
        }
    }

    private func clear() {
        let m = CalendarModel.shared
        m.title = nil; m.start = nil; m.end = nil; m.id = nil; m.location = nil; m.joinURL = nil
    }

    private func load() {
        guard !loading else { return }
        loading = true
        let queryStore = self.queryStore
        queue.async {
            let store = queryStore.store
            let now = Date()
            let calendars = store.calendars(for: .event)
            let predicate = store.predicateForEvents(withStart: now.addingTimeInterval(-43200), end: now.addingTimeInterval(7 * 86400), calendars: calendars)
            let event = store.events(matching: predicate)
                .filter { !$0.isAllDay && $0.status != .canceled && $0.endDate > now }
                .sorted { $0.startDate < $1.startDate }.first
            let title = event?.title, start = event?.startDate, end = event?.endDate, id = event?.eventIdentifier
            let location = event?.location
            let join = event.flatMap { CalendarEngine.meetingURL(in: [$0.url?.absoluteString, $0.location, $0.notes]) }
            let color = event?.calendar.color
            let name = event?.calendar.title ?? ""
            let count = calendars.count
            Task { @MainActor in
                CalendarEngine.shared.loading = false
                let m = CalendarModel.shared
                if m.title != title { m.title = title }
                if m.start != start { m.start = start }
                if m.end != end { m.end = end }
                if m.id != id { m.id = id }
                if m.location != location { m.location = location }
                if m.joinURL != join { m.joinURL = join }
                if let color { m.color = Color(nsColor: color) }
                m.calendarName = name
                m.status = count == 0 ? "No calendars yet. Add an account in Calendar." : (title == nil ? "Nothing timed in the next seven days." : "Connected to \(count) calendars.")
            }
        }
    }

    /// Finds a video-call link (Zoom, Meet, Teams, Webex, FaceTime) in an event.
    nonisolated static func meetingURL(in fields: [String?]) -> URL? {
        let hosts = ["zoom.us", "meet.google.com", "teams.microsoft.com", "teams.live.com", "webex.com", "facetime.apple.com", "whereby.com", "around.co"]
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return nil }
        for field in fields.compactMap({ $0 }) {
            let range = NSRange(field.startIndex..., in: field)
            for match in detector.matches(in: field, range: range) {
                if let url = match.url, let host = url.host?.lowercased(), hosts.contains(where: { host.hasSuffix($0) }) { return url }
            }
        }
        return nil
    }
}
