import AppKit
import SwiftUI

struct SettingsRootView: View {
    @ObservedObject var settings: SettingsStore
    @ObservedObject var registry: ModuleRegistry
    @ObservedObject var appUpdater: AppUpdater

    static let size = CGSize(width: 600, height: 540)
    @State private var selection = "general"

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                List(selection: $selection) {
                    destination("General", icon: "gearshape", id: "general")
                    Section("Modules") {
                        ForEach(registry.modules, id: \.id) { module in
                            destination(module.title, icon: module.systemImage, id: module.id)
                        }
                    }
                    Section {
                        destination("About", icon: "info.circle", id: "about")
                    }
                }
                .listStyle(.sidebar)
                .frame(width: 168)
                Divider()
                Group {
                    if selection == "about" {
                        AboutSettingsTab()
                    } else if let module = registry.module(id: selection) {
                        ModuleSettingsTab(module: module, settings: settings)
                            .id(module.id)
                    } else {
                        GeneralSettingsTab(settings: settings, appUpdater: appUpdater)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            Divider()
            settingsFooter
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }

    private var settingsFooter: some View {
        HStack {
            Spacer()
            Button("Quit Morganizer") {
                NSApplication.shared.terminate(nil)
            }
            .help("Quit Morganizer")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private func destination(_ title: String, icon: String, id: String) -> some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: icon)
                .foregroundStyle(selection == id ? Color.primary : Color.accentColor)
        }
        .tag(id)
    }
}

private struct GeneralSettingsTab: View {
    @ObservedObject var settings: SettingsStore
    @ObservedObject var appUpdater: AppUpdater

    var body: some View {
        Form {
            Section("General") {
                Toggle("Launch at login", isOn: $settings.launchAtLogin)
                    .onChange(of: settings.launchAtLogin) { _, value in
                        try? LaunchAtLogin.setEnabled(value)
                    }
                Toggle("Show menu bar icon", isOn: $settings.showMenuBarItem)
            }
            UpdatesSettingsSection(appUpdater: appUpdater)
            Section("Island") {
                Picker("Island style", selection: $settings.islandStyle) {
                    ForEach(IslandStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }
                Text("Automatic uses the camera notch when the display has one, and a floating capsule on other displays.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("Keyboard shortcut") {
                LabeledContent("Toggle island") {
                    Text("⌥ Space")
                        .fontWeight(.medium)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 5))
                }
            }
            Section("Accessibility") {
                AccessibilitySettingsStatusView(showsSetupButton: false)
                Button("Set up Accessibility") {
                    AccessibilitySetupCoordinator.shared.openFromUserAction()
                }
            }
        }
        .formStyle(.grouped)
    }
}

private struct ModuleSettingsTab: View {
    let module: any MorganizerModule
    @ObservedObject var settings: SettingsStore

    var body: some View {
        Form {
            Section(module.title) {
                if module.runsOutsideExpandedIsland {
                    Toggle("Enable", isOn: moduleEnabledBinding)
                    Toggle("Show in island", isOn: showInIslandBinding)
                        .disabled(!moduleIsEnabled)
                    if !moduleIsEnabled {
                        Text("Enable this module to show it in the island.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Toggle("Show in island", isOn: moduleEnabledBinding)
                }
                module.settingsContentErased()
            }
        }
        .formStyle(.grouped)
    }

    private var moduleIsEnabled: Bool {
        settings.isModuleEnabled(id: module.id)
    }

    private var moduleEnabledBinding: Binding<Bool> {
        Binding(
            get: { settings.isModuleEnabled(id: module.id) },
            set: { settings.setModuleEnabled(id: module.id, enabled: $0) }
        )
    }

    private var showInIslandBinding: Binding<Bool> {
        Binding(
            get: {
                guard moduleIsEnabled else { return false }
                return settings.preferredShowInIsland(id: module.id)
            },
            set: { settings.setModuleShownInIsland(id: module.id, shown: $0) }
        )
    }
}

struct AboutSettingsTab: View {
    var body: some View {
        VStack(spacing: 10) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .frame(width: 88, height: 88)
            Text("Morganizer")
                .font(.title2.bold())
            Text("Version \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0")")
                .foregroundStyle(.secondary)
            Link("hej@golife.se", destination: URL(string: "mailto:hej@golife.se")!)
            Text("© GoLife AB 2026. Source-Available Non-Commercial license.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.top, 12)
        }
        .padding(24)
    }
}