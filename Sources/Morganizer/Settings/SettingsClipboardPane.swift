// Settings window, laid out like System Settings: a sidebar of panes, each a
// grouped form.

import AppKit
import SwiftUI
import ServiceManagement


// MARK: Clipboard

struct ClipboardPane: View {
    @AppStorage("clipboardHistory") private var enabled = true
    @AppStorage("clipWords") private var words = true
    @AppStorage("clipLinkPreviews") private var previews = true
    @AppStorage("undoHistory") private var undo = true
    @AppStorage("historyHours") private var hours = 24.0
    var body: some View {
        Form {
            Section { PaneHeader(pane: .clipboard, detail: "What you copied, closed and moved, ready to bring back. ⌃⌥V opens your copies. The Undo tab in the island has the rest.") }
            Section {
                Toggle("Keep clipboard history", isOn: $enabled)
                Toggle("Find words inside copied images", isOn: $words).disabled(!enabled)
                Toggle("Preview copied links", isOn: $previews).disabled(!enabled)
                Button("Open Clipboard History (⌃⌥V)") { ClipboardController.shared.show() }
                AccessibilityRow(reason: "Lets Morganizer paste for you. Without it, clips are copied and you press ⌘V.")
            } header: { Text("Copies") } footer: {
                Text("When you select a copied link, Morganizer visits it to show the page or play a few quiet seconds of the video. It never signs in, keeps no cookies, and waits for your click on links that look private.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section {
                Toggle("Remember what I close and move", isOn: $undo).onChange(of: undo) { _, _ in RecentsModel.shared.sync() }
            } header: { Text("Undo") } footer: {
                Text("⌃⌥Z reopens the last app you quit, or puts back the last file you moved, renamed or trashed in Finder. It works for your Desktop, Documents, Downloads, Pictures, Music, Movies and iCloud Drive.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section {
                Picker("Keep for", selection: $hours) { Text("24 hours").tag(24.0); Text("7 days").tag(168.0) }
                    .onChange(of: hours) { _, _ in RecentsModel.shared.prune(); ClipboardModel.shared.prune() }
                LabeledContent("Saved now") { Text("\(ClipboardModel.shared.items.count) copies, \(RecentsModel.shared.actions.count) to undo").foregroundStyle(.secondary) }
                Button("Clear Everything (Keep Pinned)", role: .destructive) { ClipboardModel.shared.clear(keepPinned: true); RecentsModel.shared.clear() }
            } header: { Text("Your history") } footer: {
                Text("Stored only on this Mac. Undo keeps names and places, never what's inside a file. Passwords from 1Password, Bitwarden, Passwords and anything marked private are never saved, and nothing is recorded while Privacy is on. Pinned copies stay until you delete them.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

