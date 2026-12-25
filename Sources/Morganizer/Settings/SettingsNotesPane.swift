// Settings window, laid out like System Settings: a sidebar of panes, each a
// grouped form.

import AppKit
import SwiftUI
import ServiceManagement


// MARK: Notes

struct NotesPane: View {
    @AppStorage("notesStart") private var start = "new"
    var body: some View {
        let m = NotesModel.shared
        Form {
            Section { PaneHeader(pane: .notes, detail: "A small floating note you can open over anything. Type, or paste a picture.") }
            Section {
                Button("Open a Note (⌃⌥N)") { NoteWindow.shared.show() }
                Picker("Start with", selection: $start) { Text("A new note").tag("new"); Text("My last note").tag("last") }
            } footer: {
                Text("If you close the note and come back within five minutes, you carry on where you were.").font(.caption).foregroundStyle(.secondary)
            }
            Section {
                Toggle("Save to Apple Notes", isOn: Binding(get: { m.connected }, set: { $0 ? m.connect() : m.disconnect() }))
                if m.refused { Button("Allow in System Settings…") { m.openPermission() } }
            } header: { Text("Apple Notes") } footer: {
                Text("New notes go to your Notes app, and you can open your existing ones from the side panel. macOS asks once. Notes with checklists, tables, scans or sharing open in Apple Notes instead, so nothing in them is lost. Without this, notes stay in Morganizer on this Mac.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

