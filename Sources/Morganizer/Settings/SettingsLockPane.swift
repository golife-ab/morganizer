// Settings window, laid out like System Settings: a sidebar of panes, each a
// grouped form.

import AppKit
import SwiftUI
import ServiceManagement


// MARK: Lock Screen

struct LockPane: View {
    @AppStorage("lockCards") private var enabled = true
    @AppStorage("lockTitles") private var titles = true
    var body: some View {
        Form {
            Section { PaneHeader(pane: .lockScreen, detail: "See what's playing and control it without unlocking. When nothing is playing, you'll see your focus timer or alarm.") }
            Section {
                Toggle("Show Morganizer on the lock screen", isOn: $enabled).onChange(of: enabled) { _, _ in LockCards.shared.reconcile() }
                Toggle("Show song titles", isOn: $titles).disabled(!enabled)
                LabeledContent("Status") { Text(LockCards.shared.status).foregroundStyle(.secondary) }
                Button("Preview on the desktop") { LockCards.shared.preview() }
            } footer: {
                Text("Uses a private macOS window layer, so a future update could turn it off. Morganizer never touches your password or sign-in.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

