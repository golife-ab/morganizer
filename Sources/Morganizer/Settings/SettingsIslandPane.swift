// Settings window, laid out like System Settings: a sidebar of panes, each a
// grouped form.

import AppKit
import SwiftUI
import ServiceManagement


// MARK: Island

struct IslandPane: View {
    @AppStorage("hoverExpand") private var hover = true
    @AppStorage("idleClock") private var clock = false
    @AppStorage("trackPeek") private var peek = true
    @AppStorage("gestures") private var gestures = true
    @AppStorage("livingLight") private var light = true
    @AppStorage("livingLightPower") private var lightPower = true
    @AppStorage("livingLightWake") private var lightWake = true
    @AppStorage("livingLightMoments") private var lightMoments = true
    @AppStorage("idleMeeting") private var meeting = true
    @AppStorage("tips") private var tips = true
    @AppStorage("spacesTab") private var spaces = false
    @AppStorage("spacesDrag") private var spacesDrag = true
    @AppStorage("spacesPictures") private var spacesPictures = false
    @AppStorage("wakeStyle") private var wakeStyle = WakeStyle.silk.rawValue
    @State private var style = P.style
    @AppStorage("compactIsland") private var compact = false
    var body: some View {
        Form {
            Section("Style") {
                HStack(spacing: 12) {
                    ForEach(IslandStyle.allCases) { s in
                        StyleOption(style: s, selected: style == s) {
                            style = s
                            IslandModel.shared.setStyle(s)
                            IslandController.shared?.layout()
                            IslandController.shared?.open(IslandModel.shared.tab, pinned: false)
                        }
                    }
                }
                .padding(.vertical, 6)
                Picker("Size when open", selection: $compact) { Text("Regular").tag(false); Text("Compact").tag(true) }
                    .pickerStyle(.segmented)
                    .onChange(of: compact) { _, on in
                        withAnimation(Motion.pick(Motion.morph)) { IslandModel.shared.compact = on }
                        IslandController.shared?.open(IslandModel.shared.tab, pinned: false)
                    }
            }
            Section("Behaviour") {
                Toggle("Open when the pointer rests on it", isOn: $hover)
                Toggle("Peek when a new song starts", isOn: $peek)
                Toggle("Two-finger swipes (skip songs, open, close)", isOn: $gestures)
                Toggle("Show the next meeting when it's within half an hour", isOn: $meeting)
                Toggle("Show a tip now and then", isOn: $tips)
            }
            Section("Desktops") {
                Toggle("Show my desktops in the island", isOn: $spaces)
                    .onChange(of: spaces) { _, on in if !on, IslandModel.shared.tab == .spaces { IslandModel.shared.tab = .media }; WindowDrag.shared.sync() }
                if spaces {
                    Toggle("Drag a window to the notch to take it to another desktop", isOn: $spacesDrag)
                        .onChange(of: spacesDrag) { _, _ in WindowDrag.shared.sync() }
                    Toggle("Show a small picture of each desktop", isOn: $spacesPictures)
                        .onChange(of: spacesPictures) { _, on in if on, !SpacePictures.allowed { SpacePictures.ask() }; SpacesModel.shared.look() }
                    AccessibilityRow(reason: "Lets the Desktops tab change desktop.")
                    Text("While this is on, Morganizer notices when you press and drag, so it can tell you're carrying a window to the notch. Off, it doesn't listen at all. Pictures need Screen Recording. They stay in memory on this Mac, and show each desktop as you last saw it.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Section("Living light") {
                Toggle("Let the screen react to your Mac", isOn: $light)
                    .onChange(of: light) { _, on in if on { LivingLight.shared.prepare() } else { LivingLight.shared.finish() } }
                if light {
                    Toggle("Plugging in and unplugging", isOn: $lightPower)
                    Toggle("Waking and unlocking", isOn: $lightWake)
                    if lightWake {
                        Picker("Wake animation", selection: $wakeStyle) {
                            ForEach(WakeStyle.allCases, id: \.rawValue) { Text($0.name).tag($0.rawValue) }
                            Divider()
                            Text("Take turns").tag("rotate")
                        }
                    }
                    Toggle("Headphones connecting and low battery", isOn: $lightMoments)
                    HStack {
                        Button("Preview charging") { LivingLight.shared.previewPower() }.disabled(!lightPower)
                        Button("Preview waking") { LivingLight.shared.previewWake() }.disabled(!lightWake)
                    }
                }
                Text("Light runs from your charger into the island, and the dark clears when you come back. Charging stays out of full-screen apps. Reduce Motion swaps both for a soft glow.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Macs without a notch") {
                Toggle("Show the time when nothing's happening", isOn: $clock)
                Text("Morganizer draws a virtual notch in the same place, so it always feels like part of the display.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

/// A small live drawing of each island style.
struct StyleOption: View {
    let style: IslandStyle
    let selected: Bool
    let action: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack(alignment: .top) {
                    LinearGradient(colors: [Color(red: 0.35, green: 0.42, blue: 0.75), Color(red: 0.75, green: 0.45, blue: 0.6)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    Rectangle().fill(Color.white.opacity(0.25)).frame(height: 9)
                    preview
                }
                .frame(width: 150, height: 86)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(selected ? Color.accentColor : Color.primary.opacity(hover ? 0.25 : 0.1), lineWidth: selected ? 2.5 : 1))
                VStack(spacing: 1) {
                    Text(style.title).font(.system(size: 12, weight: .semibold))
                    Text(style.detail).font(.system(size: 10.5)).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(width: 150)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .scaleEffect(hover && !selected ? 1.02 : 1)
        .animation(Motion.snappy, value: hover)
    }

    @ViewBuilder private var preview: some View {
        switch style {
        case .notch:
            IslandShape(flare: 3, radius: 9).fill(Color.black).frame(width: 96, height: 30)
                .overlay(alignment: .top) { HStack { Circle().fill(.pink).frame(width: 7, height: 7); Spacer(); Capsule().fill(.mint).frame(width: 9, height: 4) }.padding(.horizontal, 10).padding(.top, 4) }
        case .glass:
            IslandShape(flare: 3, radius: 12).fill(Color.black.opacity(0.45)).background(.ultraThinMaterial, in: IslandShape(flare: 3, radius: 12))
                .overlay(LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .center).clipShape(IslandShape(flare: 3, radius: 12)))
                .frame(width: 110, height: 52)
        case .floating:
            Capsule().fill(Color.black.opacity(0.5)).background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.35), lineWidth: 0.6))
                .frame(width: 92, height: 14).padding(.top, 3)
                .shadow(color: .black.opacity(0.3), radius: 4, y: 2)
        }
    }
}

