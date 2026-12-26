import Sparkle
import SwiftUI

/// Settings controls for Sparkle automatic checks and optional background download/install.
struct UpdatesSettingsSection: View {
    @ObservedObject var appUpdater: AppUpdater

    @State private var automaticallyChecksForUpdates: Bool
    @State private var automaticallyDownloadsUpdates: Bool

    init(appUpdater: AppUpdater) {
        self.appUpdater = appUpdater
        _automaticallyChecksForUpdates = State(initialValue: appUpdater.updater.automaticallyChecksForUpdates)
        _automaticallyDownloadsUpdates = State(initialValue: appUpdater.updater.automaticallyDownloadsUpdates)
    }

    var body: some View {
        Section("Updates") {
            Toggle("Automatically check for updates", isOn: $automaticallyChecksForUpdates)
                .onChange(of: automaticallyChecksForUpdates) { _, value in
                    appUpdater.updater.automaticallyChecksForUpdates = value
                    if !value {
                        automaticallyDownloadsUpdates = false
                    }
                }
            Toggle("Automatically download and install updates", isOn: $automaticallyDownloadsUpdates)
                .disabled(!automaticallyChecksForUpdates || !appUpdater.updater.allowsAutomaticUpdates)
                .onChange(of: automaticallyDownloadsUpdates) { _, value in
                    appUpdater.updater.automaticallyDownloadsUpdates = value
                }
            Button("Check for Updates…") {
                appUpdater.checkForUpdates()
            }
            .disabled(!appUpdater.canCheckForUpdates)
            Text("Updates are downloaded from the signed Morganizer release feed.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
