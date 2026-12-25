// Settings window, laid out like System Settings: a sidebar of panes, each a
// grouped form.

import AppKit
import SwiftUI
import ServiceManagement


// MARK: Privacy

struct PrivacyPane: View {
    @AppStorage("autoPrivacyShare") private var share = true
    @AppStorage("autoPrivacyMirror") private var mirror = true
    @AppStorage("autoPrivacyCamera") private var camera = false
    var body: some View {
        Form {
            Section { PaneHeader(pane: .privacy, detail: "Privacy hides song titles, notes, meetings and alerts, and pauses clipboard history. Morganizer can turn it on for you.") }
            Section {
                LockToggle(title: "Lock clipboard history", place: .clips)
                LockToggle(title: "Lock notes", place: .notes)
            } header: { Text("Touch ID") } footer: {
                Text("Asks for Touch ID or your Mac's password before opening them. One yes lasts five minutes, or until your Mac locks. macOS does the check; Morganizer never sees your fingerprint or password.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Turn Privacy on automatically when") {
                Toggle("My screen is being shared or watched", isOn: $share)
                Toggle("I'm presenting (display mirroring)", isOn: $mirror)
                Toggle("My camera is on", isOn: $camera)
            }
            Section {
                LabeledContent("Right now") {
                    Text(Activities.shared.privacy ? (PrivacyGuard.shared.reason.map { "On · \($0)" } ?? "On") : "Off").foregroundStyle(.secondary)
                }
                Button(Activities.shared.privacy ? "Turn Privacy Off" : "Turn Privacy On") {
                    PrivacyGuard.shared.manualToggle(); withAnimation { Activities.shared.privacy.toggle() }
                }
            } footer: {
                Text("Screen sharing is detected for macOS Screen Sharing and Zoom, Webex and Teams screen shares. Browser-based sharing may not be detected — use ⌃⌥P.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

struct LockToggle: View {
    let title: String, place: Unlock.Place
    @State private var on: Bool
    init(title: String, place: Unlock.Place) { self.title = title; self.place = place; _on = State(initialValue: place.on) }
    var body: some View {
        Toggle(title, isOn: Binding(get: { on }, set: { want in Unlock.shared.set(place, on: want) { on = $0 } }))
    }
}

