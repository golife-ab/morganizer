import AppKit
import SwiftUI
import UniformTypeIdentifiers


// MARK: - Today (meetings, live activities, alarms, alerts)

enum TodayLayout {
    @MainActor static var height: CGFloat {
        let live = LiveCenter.shared, cal = CalendarModel.shared
        var h: CGFloat = 0
        let activities = min(2, live.activities.count)
        h += CGFloat(activities) * 60
        h += cal.title != nil ? 68 : 46
        h += 46                                    // alarm row
        if !live.notices.isEmpty { h += 30 }       // latest alert line
        let rows = activities + 2 + (live.notices.isEmpty ? 0 : 1)
        return min(300, h + CGFloat(max(0, rows - 1)) * Space.s)
    }
}

struct TodayCard: View {
    var body: some View {
        let live = LiveCenter.shared
        VStack(spacing: Space.s) {
            ForEach(live.activities.prefix(2)) { a in
                Well(vertical: 6) { ActivityRow(activity: a) }.frame(height: 60)
            }
            MeetingRow()
            AlarmRow()
            if let latest = live.notices.first {
                HStack(spacing: 8) {
                    Image(systemName: latest.symbol).font(.system(size: 10.5, weight: .semibold)).foregroundStyle(latest.tint).frame(width: 16)
                    Text(latest.title).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                    Text(latest.detail).font(.system(size: 12)).foregroundStyle(Ink.tertiary).lineLimit(1)
                    Spacer(minLength: 4)
                    Text(latest.date, style: .time).font(.system(size: 11)).foregroundStyle(Ink.quaternary)
                    Button { withAnimation(Motion.smooth) { live.notices.removeAll() } } label: { Image(systemName: "xmark").font(.system(size: 8.5, weight: .bold)) }
                        .buttonStyle(IconButtonStyle(size: 18)).help("Clear alerts")
                }
                .padding(.horizontal, 6).frame(height: 30)
            }
            Spacer(minLength: 0)
        }
    }
}

struct MeetingRow: View {
    var body: some View {
        let cal = CalendarModel.shared
        if let title = cal.title, let start = cal.start {
            TimelineView(.periodic(from: .now, by: 30)) { ctx in
                let live = start <= ctx.date
                Well {
                    HStack(spacing: Space.m) {
                        RoundedRectangle(cornerRadius: 2).fill(cal.color).frame(width: 4, height: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(live ? "Now · \(countdown(start, cal.end, now: ctx.date)) left" : "Up next · in \(countdown(start, cal.end, now: ctx.date))")
                                .font(.system(size: 11, weight: .semibold)).foregroundStyle(cal.color)
                            Text(title).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                            Text(range(start, cal.end)).font(.system(size: 11)).foregroundStyle(Ink.tertiary).lineLimit(1)
                        }
                        Spacer(minLength: 6)
                        if let join = cal.joinURL {
                            Button { NSWorkspace.shared.open(join) } label: { Label("Join", systemImage: "video.fill") }
                                .buttonStyle(start.timeIntervalSince(ctx.date) < 900 ? ChipButtonStyle(prominent: true, tint: Ink.focus) : ChipButtonStyle())
                        } else {
                            Button { if let url = URL(string: "ical://date/\(Int(start.timeIntervalSinceReferenceDate))") { NSWorkspace.shared.open(url) } } label: {
                                Image(systemName: "arrow.up.right").font(.system(size: 10, weight: .bold))
                            }
                            .buttonStyle(IconButtonStyle(size: 26, filled: true)).help("Open in Calendar")
                        }
                    }
                }
                .frame(height: 68)
            }
        } else {
            Well {
                HStack(spacing: Space.m) {
                    Image(systemName: cal.connected ? "calendar.badge.checkmark" : "calendar").font(.system(size: 14, weight: .medium)).foregroundStyle(Ink.secondary).frame(width: 22)
                    Text(cal.connected ? "No more meetings this week" : (cal.denied ? "Calendar access is off" : "See your next meeting here"))
                        .font(.system(size: 13, weight: .medium)).foregroundStyle(cal.connected ? Ink.secondary : Ink.primary)
                    Spacer()
                    if !cal.connected {
                        Button(cal.denied ? "Settings" : "Connect") {
                            if cal.denied, let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") { NSWorkspace.shared.open(url) }
                            else { CalendarEngine.shared.connect() }
                        }.buttonStyle(ChipButtonStyle())
                    }
                }
            }
            .frame(height: 46)
        }
    }

    private func range(_ start: Date, _ end: Date?) -> String {
        let s = start.formatted(date: Calendar.current.isDateInToday(start) ? .omitted : .abbreviated, time: .shortened)
        guard let end else { return s }
        return s + " – " + end.formatted(date: .omitted, time: .shortened)
    }

    private func countdown(_ start: Date, _ end: Date?, now: Date) -> String {
        let target = start > now ? start : (end ?? start)
        let minutes = max(0, Int(ceil(target.timeIntervalSince(now) / 60)))
        if minutes >= 1440 { return "\(minutes / 1440)d" }
        if minutes >= 60 { return "\(minutes / 60)h \(minutes % 60)m" }
        return "\(minutes)m"
    }
}

struct AlarmRow: View {
    @State private var time = Calendar.current.date(bySettingHour: 7, minute: 0, second: 0, of: Date()) ?? Date()
    var body: some View {
        let live = LiveCenter.shared
        Well {
            HStack(spacing: Space.m) {
                Image(systemName: live.alarmRinging ? "alarm.waves.left.and.right.fill" : "alarm.fill")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.alarm).frame(width: 22)
                    .symbolEffect(.pulse, options: .repeating, isActive: live.alarmRinging)
                if live.alarmRinging {
                    Text("Time's up").font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Button("Snooze") { live.snooze() }.buttonStyle(ChipButtonStyle())
                    Button("Stop") { live.stopAlarm() }.buttonStyle(ChipButtonStyle(prominent: true, tint: Ink.alarm))
                } else if let date = live.alarmDate {
                    Text(date.formatted(date: .omitted, time: .shortened)).font(.system(size: 13, weight: .semibold)).monospacedDigit()
                    Text(date, style: .relative).font(.system(size: 11)).foregroundStyle(Ink.tertiary)
                    Spacer()
                    Button("Cancel") { live.stopAlarm() }.buttonStyle(ChipButtonStyle())
                } else {
                    Text("Alarm").font(.system(size: 13, weight: .semibold))
                    Spacer()
                    DatePicker("Alarm time", selection: $time, displayedComponents: .hourAndMinute).labelsHidden().datePickerStyle(.field).controlSize(.small).fixedSize()
                    Button("Set") { live.setAlarm(LiveCenter.nextAlarm(time: time)); haptic() }.buttonStyle(ChipButtonStyle(tinted: Ink.alarm))
                }
            }
        }
        .frame(height: 46)
    }
}

