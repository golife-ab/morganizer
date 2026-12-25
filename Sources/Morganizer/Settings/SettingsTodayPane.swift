// Settings window, laid out like System Settings: a sidebar of panes, each a
// grouped form.

import AppKit
import SwiftUI
import ServiceManagement


// MARK: Today & Alerts

struct TodayPane: View {
    @AppStorage("showCalendar") private var calendar = true
    @AppStorage("mirrorBanners") private var mirror = false
    @AppStorage("allowLocalAlerts") private var local = false
    @AppStorage("iphoneActivities") private var iphone = true
    @AppStorage("clearShelf") private var clearShelf = true
    var body: some View {
        let cal = CalendarModel.shared, live = LiveCenter.shared
        Form {
            Section { PaneHeader(pane: .today, detail: "Your next meeting with a one-click Join, alarms, iPhone Live Activities, and alerts that matter.") }
            Section("Up Next") {
                Toggle("Show my next meeting", isOn: $calendar).onChange(of: calendar) { _, _ in CalendarEngine.shared.refresh() }
                LabeledContent("Calendar") { Text(cal.status).foregroundStyle(.secondary).lineLimit(2) }
                if !cal.connected {
                    Button(cal.denied ? "Open Privacy Settings…" : "Connect Calendar…") {
                        if cal.denied, let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") { NSWorkspace.shared.open(url) }
                        else { CalendarEngine.shared.connect() }
                    }
                }
                LabeledContent {
                    Button("Add Account…") { CalendarEngine.addAccount() }
                } label: {
                    Text("Use Google Calendar")
                    Text("Choose Google, sign in, and leave Calendars on. Your meetings show up here by themselves.").font(.caption).foregroundStyle(.secondary)
                }
            }
            Section {
                Toggle("Show iPhone Live Activities", isOn: $iphone)
                AccessibilityRow(reason: "Lets Morganizer read the Live Activities macOS shows in the menu bar.")
            } header: {
                Text("iPhone Live Activities")
            } footer: {
                Text("Rides, deliveries, scores and timers from your iPhone appear in the island when macOS shows them on this Mac (iPhone Mirroring set up). Best effort — macOS has no public API for this.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Alerts") {
                LabeledContent("macOS notifications") { Text(live.permission).foregroundStyle(.secondary).lineLimit(2) }
                Button("Turn On Notifications…") { live.enableNotifications() }
                Toggle("Show other apps' banners in the island", isOn: $mirror)
                if mirror { Text(live.bridgeStatus).font(.caption).foregroundStyle(.secondary) }
                Toggle("Allow Shortcuts to post alerts and activities", isOn: $local)
                if local {
                    Text("morganizer://notify?title=…&body=…   ·   morganizer://activity?id=…&title=…&detail=…&progress=0.5").font(.caption.monospaced()).foregroundStyle(.secondary).textSelection(.enabled)
                }
                HStack {
                    Button("Show a sample alert") { live.post(title: "Your export is ready", detail: "A sample alert from Morganizer", kind: "preview", notify: false) }
                    Button("Ring an alarm in 10 seconds") { live.setAlarm(Date().addingTimeInterval(10)) }.disabled(live.alarmDate != nil || live.alarmRinging)
                }
            }
            Section("Shelf") {
                Toggle("Clear the shelf after an hour", isOn: $clearShelf)
            }
        }
        .formStyle(.grouped)
    }
}

