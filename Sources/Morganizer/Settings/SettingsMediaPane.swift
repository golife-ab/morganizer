// Settings window, laid out like System Settings: a sidebar of panes, each a
// grouped form.

import AppKit
import SwiftUI
import ServiceManagement


// MARK: Now Playing

struct MediaPane: View {
    @AppStorage("hudVolume") private var volume = true
    @AppStorage("hudBrightness") private var brightness = true
    @AppStorage("hudBattery") private var battery = true
    var body: some View {
        Form {
            Section { PaneHeader(pane: .media, detail: "Works with Music, Spotify, Podcasts, browsers and most players. The island shows which app is playing.") }
            Section("Show in the island") {
                Toggle("Volume", isOn: $volume)
                Toggle("Display brightness", isOn: $brightness)
                Toggle("Charging", isOn: $battery)
                Text("These appear alongside macOS's own indicators; Morganizer doesn't replace them.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Connection") {
                LabeledContent("Status") { Text(MediaModel.shared.error ?? (MediaModel.shared.active ? "Playing from \(MediaModel.shared.appName)" : "Ready")).foregroundStyle(.secondary) }
                Button("Reconnect") { MediaEngine.shared.retry() }
            }
        }
        .formStyle(.grouped)
    }
}

