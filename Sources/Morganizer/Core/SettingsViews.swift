import SwiftUI

struct SettingsRootView: View {
    @ObservedObject var settings: SettingsStore
    @ObservedObject var registry: ModuleRegistry

    var body: some View {
        TabView {
            GeneralSettingsTab(settings: settings)
                .tabItem { Label("General", systemImage: "gearshape") }

            ModulesSettingsTab(registry: registry, settings: settings)
                .tabItem { Label("Modules", systemImage: "square.grid.2x2") }

            AboutSettingsTab()
                .tabItem { Label("About", systemImage: "info.circle") }
        }
        .frame(width: 460, height: 340)
    }
}

private struct GeneralSettingsTab: View {
    @ObservedObject var settings: SettingsStore

    var body: some View {
        Form {
            Toggle("Launch at Login", isOn: $settings.launchAtLogin)
                .onChange(of: settings.launchAtLogin) { _, value in
                    try? LaunchAtLogin.setEnabled(value)
                }
            Toggle("Show menu bar icon", isOn: $settings.showMenuBarItem)
            Text("Press ⌥Space (default) or use the menu bar to toggle the island.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
        .padding()
    }
}

private struct ModulesSettingsTab: View {
    @ObservedObject var registry: ModuleRegistry
    @ObservedObject var settings: SettingsStore

    var body: some View {
        Form {
            if registry.modules.isEmpty {
                ContentUnavailableView(
                    "No modules yet",
                    systemImage: "puzzlepiece.extension",
                    description: Text("Feature modules will appear here in a future update.")
                )
            } else {
                ForEach(registry.modules.map(\.id), id: \.self) { moduleID in
                    if let module = registry.module(id: moduleID) {
                        Section(module.title) {
                            Toggle(isOn: moduleEnabledBinding(module)) {
                                Label(module.title, systemImage: module.systemImage)
                            }
                            module.settingsContentErased()
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    private func moduleEnabledBinding(_ module: any MorganizerModule) -> Binding<Bool> {
        Binding(
            get: { settings.isModuleEnabled(id: module.id) },
            set: { settings.setModuleEnabled(id: module.id, enabled: $0) }
        )
    }
}

struct AboutSettingsTab: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Morganizer")
                .font(.title2.bold())
            Text("Version 1.0.0")
                .foregroundStyle(.secondary)
            Text("© GoLife AB 2026. Source-Available Non-Commercial license.")
                .fixedSize(horizontal: false, vertical: true)
            Link("hej@golife.se", destination: URL(string: "mailto:hej@golife.se")!)
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}