import AppKit
import SwiftUI
import ServiceManagement


enum SettingsPane: String, CaseIterable, Identifiable {
    case general, island, media, today, devices, drop, clipboard, notes, privacy, lockScreen, about
    var id: String { rawValue }
    var title: String {
        switch self {
        case .general: return "General"
        case .island: return "Island"
        case .media: return "Now Playing"
        case .today: return "Today & Alerts"
        case .devices: return "Devices"
        case .drop: return "Drop"
        case .clipboard: return "Clipboard & Undo"
        case .notes: return "Notes"
        case .privacy: return "Privacy"
        case .lockScreen: return "Lock Screen"
        case .about: return "About"
        }
    }
    var symbol: String {
        switch self {
        case .general: return "gearshape.fill"
        case .island: return "capsule.fill"
        case .media: return "play.fill"
        case .today: return "calendar"
        case .devices: return "headphones"
        case .drop: return "paperplane.fill"
        case .clipboard: return "doc.on.clipboard.fill"
        case .notes: return "square.and.pencil"
        case .privacy: return "hand.raised.fill"
        case .lockScreen: return "lock.fill"
        case .about: return "info.circle.fill"
        }
    }
    var tint: Color {
        switch self {
        case .general: return .gray
        case .island: return Color(white: 0.15)
        case .media: return .pink
        case .today: return .red
        case .devices: return .blue
        case .drop: return .cyan
        case .clipboard: return .orange
        case .notes: return .yellow
        case .privacy: return .indigo
        case .lockScreen: return .purple
        case .about: return .gray
        }
    }
}

struct SettingsRoot: View {
    static var initialPane: SettingsPane = .general
    @State private var pane: SettingsPane? = SettingsRoot.initialPane
    var body: some View {
        NavigationSplitView {
            List(selection: $pane) {
                Section { ForEach([SettingsPane.general, .island]) { row($0) } }
                Section { ForEach([SettingsPane.media, .today, .devices, .drop, .clipboard, .notes]) { row($0) } }
                Section { ForEach([SettingsPane.privacy, .lockScreen, .about]) { row($0) } }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(210)
        } detail: {
            Group {
                switch pane ?? .general {
                case .general: GeneralPane()
                case .island: IslandPane()
                case .media: MediaPane()
                case .today: TodayPane()
                case .devices: DevicesPane()
                case .drop: DropPane()
                case .clipboard: ClipboardPane()
                case .notes: NotesPane()
                case .privacy: PrivacyPane()
                case .lockScreen: LockPane()
                case .about: AboutPane()
                }
            }
            .navigationTitle((pane ?? .general).title)
        }
        .frame(minWidth: 760, minHeight: 540)
    }

    private func row(_ item: SettingsPane) -> some View {
        Label {
            Text(item.title)
        } icon: {
            Image(systemName: item.symbol).font(.system(size: 11, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(item.tint.gradient))
        }
        .tag(item)
    }
}

struct PaneHeader: View {
    var pane: SettingsPane
    var detail: String
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: pane.symbol).font(.system(size: 26, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 58, height: 58)
                .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(pane.tint.gradient))
            Text(pane.title).font(.system(size: 17, weight: .bold))
            Text(detail).font(.system(size: 12)).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 380)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
    }
}

struct AccessibilityRow: View {
    var reason: String
    @State private var trusted = AXIsProcessTrusted()
    var body: some View {
        LabeledContent {
            if trusted { Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(.green) }
            else {
                Button("Allow…") {
                    _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text("Accessibility")
                Text(reason).font(.caption).foregroundStyle(.secondary)
            }
        }
        .onReceive(Timer.publish(every: 2, on: .main, in: .common).autoconnect()) { _ in trusted = AXIsProcessTrusted() }
    }
}

