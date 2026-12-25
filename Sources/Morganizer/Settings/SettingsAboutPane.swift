// Settings window, laid out like System Settings: a sidebar of panes, each a
// grouped form.

import AppKit
import SwiftUI
import ServiceManagement


// MARK: About

struct AboutPane: View {
    @AppStorage("updateAutoCheck") private var autoCheck = true
    @AppStorage("updateAutoDownload") private var autoDownload = true
    @AppStorage("shareAnonymousStats") private var shareStats = true
    var body: some View {
        let u = Updater.shared
        VStack(spacing: 10) {
            Spacer()
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 112, height: 112)
                .shadow(color: .black.opacity(0.2), radius: 12, y: 6)
            Text("Morganizer").font(.system(size: 28, weight: .bold))
            Text("Version \(Updater.currentVersion)").foregroundStyle(.secondary)
            Text("A Dynamic Island for your Mac. Local, private and open source.")
                .font(.system(size: 13)).foregroundStyle(.secondary).padding(.top, 4)
            UpdateBox().padding(.top, 10)
            HStack(spacing: 16) {
                Toggle("Check for updates automatically", isOn: $autoCheck)
                Toggle("Download and install them", isOn: $autoDownload).disabled(!autoCheck)
            }
            .toggleStyle(.checkbox).font(.system(size: 12)).padding(.top, 2)
            Toggle("Count this Mac anonymously", isOn: $shareStats)
                .toggleStyle(.checkbox).font(.system(size: 12))
                .help("Once a day Morganizer sends a random ID, its version, the macOS version and the chip type, so we know how many Macs use it. Nothing about you or what you do.")
            HStack(spacing: 10) {
                Link("Source on GitHub", destination: URL(string: "https://github.com/golife-ab/morganizer")!)
                Text("·").foregroundStyle(.tertiary)
                Link("Support Morganizer", destination: URL(string: "https://selar.com/showlove/morganizer?currency=USD")!)
                Text("·").foregroundStyle(.tertiary)
                Link("Media engine (BSD-3)", destination: URL(string: "https://github.com/ungive/mediaremote-adapter")!)
                Text("·").foregroundStyle(.tertiary)
                Link("SkyLightWindow (MIT)", destination: URL(string: "https://github.com/Lakr233/SkyLightWindow")!)
            }
            .font(.system(size: 11)).padding(.top, 8)
            Spacer()
            Text("MIT licensed. No accounts, no ads, nothing about you leaves this Mac. Update checks ask GitHub once a day; the anonymous count sends a random ID and version numbers.")
                .multilineTextAlignment(.center).frame(maxWidth: 520)
                .font(.system(size: 11)).foregroundStyle(.tertiary).padding(.bottom, 16)
            let _ = u.state
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Update status with one clear action.
struct UpdateBox: View {
    var body: some View {
        let u = Updater.shared
        HStack(spacing: 10) {
            switch u.state {
            case .checking:
                ProgressView().controlSize(.small); Text("Checking for updates…").foregroundStyle(.secondary)
            case .downloading(let p):
                ProgressView(value: p).frame(width: 140); Text("Downloading update…").foregroundStyle(.secondary)
            case .available(let v):
                Text("Morganizer \(v) is available.")
                Button("Download") { u.download() }
            case .ready(let v):
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                Text("Morganizer \(v) is ready.")
                Button("Restart to Update") { u.installAndRelaunch() }.buttonStyle(.borderedProminent)
            case .upToDate:
                Image(systemName: "checkmark.circle").foregroundStyle(.secondary)
                Text("Morganizer is up to date.").foregroundStyle(.secondary)
                Button("Check Again") { u.check(userInitiated: true) }
            case .failed(let m):
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                Text(m).foregroundStyle(.secondary).lineLimit(2)
                Button("Try Again") { u.check(userInitiated: true) }
            case .idle:
                Button("Check for Updates") { u.check(userInitiated: true) }
                if let d = u.lastChecked { Text("Last checked \(d.formatted(.relative(presentation: .named)))").foregroundStyle(.tertiary) }
            }
        }
        .font(.system(size: 12))
        .frame(height: 28)
    }
}
