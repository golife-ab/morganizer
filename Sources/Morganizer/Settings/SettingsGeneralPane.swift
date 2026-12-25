// Settings window, laid out like System Settings: a sidebar of panes, each a
// grouped form.

import AppKit
import SwiftUI
import ServiceManagement


// MARK: General

struct GeneralPane: View {
    @AppStorage("preferredDisplay") private var display = "automatic"
    @AppStorage("alwaysVisible") private var alwaysVisible = false
    @AppStorage("haptics") private var haptics = true
    @State private var launch = SMAppService.mainApp.status == .enabled
    var body: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 62, height: 62)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Morganizer").font(.system(size: 20, weight: .bold))
                        Text("The island for your Mac. Music, focus, files and what's next, right where you look.").font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }
            Section {
                Toggle("Open Morganizer at login", isOn: $launch)
                    .onChange(of: launch) { _, value in AppDelegate.shared?.syncLaunchAtLogin(value); launch = SMAppService.mainApp.status == .enabled }
                Toggle("Gentle trackpad feedback", isOn: $haptics)
            }
            Section("Display") {
                Picker("Show the island on", selection: $display) {
                    Text("Automatic (built-in display)").tag("automatic")
                    ForEach(NSScreen.screens, id: \.self) { screen in
                        Text(screen.localizedName).tag(String(IslandController.displayID(screen)))
                    }
                }
                .onChange(of: display) { _, _ in IslandController.shared?.layout() }
                Toggle("Stay visible over full-screen apps", isOn: $alwaysVisible)
                    .onChange(of: alwaysVisible) { _, _ in IslandController.shared?.scheduleFullscreenCheck() }
            }
            Section("Keyboard") {
                LabeledContent("Open or close the island") { Text("⌃⌥Space").monospaced() }
                LabeledContent("Clipboard history") { Text("⌃⌥V").monospaced() }
                LabeledContent("Undo the last thing you closed or moved") { Text("⌃⌥Z").monospaced() }
                LabeledContent("Floating note") { Text("⌃⌥N").monospaced() }
                LabeledContent("Privacy mode") { Text("⌃⌥P").monospaced() }
            }
        }
        .formStyle(.grouped)
    }
}

