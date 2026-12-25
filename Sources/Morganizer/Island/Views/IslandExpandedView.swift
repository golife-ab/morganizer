import AppKit
import SwiftUI
import UniformTypeIdentifiers


// MARK: - Expanded

struct ExpandedContent: View {
    var body: some View {
        let model = IslandModel.shared
        let g = model.geometry
        VStack(spacing: 0) {
            if model.style == .floating {
                IslandHeader().frame(height: 44).zIndex(1)
            } else if model.headerInBar {
                IslandHeader().frame(height: max(g.barHeight, 36)).zIndex(1)
            } else {
                Color.clear.frame(height: g.barHeight)
                IslandHeader().frame(height: 36).zIndex(1)
            }
            ZStack {
                if model.dropTargeted && P.drop {
                    DragTargets().transition(.materialize)
                } else {
                card(model.tab)
                    .id(model.tab)
                    .transition(.asymmetric(
                        insertion: .move(edge: model.tabForward ? .trailing : .leading).combined(with: .opacity),
                        removal: .move(edge: model.tabForward ? .leading : .trailing).combined(with: .opacity)))
                }
            }
            .frame(height: model.expandedContentHeight)
            .padding(.top, Space.cardTop)
            .clipped()
            TipLine()
            Spacer(minLength: 0)
        }
        .padding(.horizontal, model.cardInset + model.flare)
        .foregroundStyle(Ink.primary)
    }

    @ViewBuilder private func card(_ tab: IslandTab) -> some View {
        if Activities.shared.privacy && [.today, .recent, .spaces].contains(tab) {
            PrivateCard()
        } else {
            switch tab {
            case .media: MediaCard()
            case .today: TodayCard()
            case .focus: FocusCard()
            case .spaces: SpacesCard()
            case .shelf: ShelfCard()
            case .drop: DropCard()
            case .recent: RecentCard()
            case .devices: DevicesCard()
            case .help: Help.Card()
            }
        }
    }
}

struct IslandHeader: View {
    var body: some View {
        let model = IslandModel.shared
        HStack(spacing: 2) {
            TabBar().layoutPriority(1)
            Spacer(minLength: 4)
            StatusButton(selected: model.tab == .devices)
            Button { NoteWindow.shared.show() } label: {
                Image(systemName: "square.and.pencil").font(.system(size: 12, weight: .semibold)).foregroundStyle(Ink.secondary)
            }
            .buttonStyle(IconButtonStyle(size: 26))
            .help("Open a note (⌃⌥N)").accessibilityLabel("Open a note")
            Button { withAnimation(Motion.snappy) { model.pinned.toggle() } } label: {
                Image(systemName: model.pinned ? "pin.fill" : "pin").font(.system(size: 12, weight: .semibold))
                    .rotationEffect(.degrees(model.pinned ? 0 : 40))
                    .foregroundStyle(model.pinned ? Ink.primary : Ink.secondary)
            }
            .buttonStyle(IconButtonStyle(size: 26))
            .help(model.pinned ? "Unpin" : "Keep open")
            Button { model.select(model.tab == .help ? model.relevantTab : .help) } label: {
                Image(systemName: "questionmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(model.tab == .help ? Ink.primary : Ink.secondary)
            }
            .buttonStyle(IconButtonStyle(size: 26))
            .help("Shortcuts and gestures").accessibilityLabel("Shortcuts and gestures")
            Button { AppDelegate.shared?.openSettings() } label: {
                Image(systemName: "gearshape.fill").font(.system(size: 12, weight: .semibold)).foregroundStyle(Ink.secondary)
            }
            .buttonStyle(IconButtonStyle(size: 26))
            .help("Morganizer Settings")
        }
    }
}

/// A segmented tab bar. The selected tab grows to show its name.
struct TabBar: View {
    @Namespace private var ns
    var body: some View {
        let model = IslandModel.shared
        HStack(spacing: 2) {
            ForEach(IslandTab.bar) { tab in
                TabPill(tab: tab, selected: model.tab == tab, namespace: ns)
            }
        }
        .padding(3)
        .background(Capsule().fill(Ink.well))
    }
}

struct TabPill: View {
    let tab: IslandTab
    let selected: Bool
    let namespace: Namespace.ID
    @State private var hover = false
    /// The open tab says its name, except in the compact size, where there isn't room.
    private var named: Bool { selected && !IslandModel.shared.compact }
    var body: some View {
        Button { IslandModel.shared.select(tab) } label: {
            HStack(spacing: 5) {
                Image(systemName: tab.symbol).symbolRenderingMode(tab == .focus ? .monochrome : .hierarchical).font(.system(size: 12, weight: .semibold))
                if named {
                    Text(tab.title).font(.system(size: 12, weight: .semibold)).lineLimit(1).fixedSize()
                        .transition(.opacity.combined(with: .scale(scale: 0.8, anchor: .leading)))
                }
            }
            .foregroundStyle(selected || hover ? Ink.primary : Ink.secondary)
            .padding(.horizontal, named ? 11 : 0)
            .frame(minWidth: 26, minHeight: 24)
            .background {
                if selected { Capsule().fill(Ink.selected).matchedGeometryEffect(id: "tab", in: namespace) }
                else if hover { Capsule().fill(Ink.fill) }
            }
            .overlay(alignment: .topTrailing) { if badge { Circle().fill(badgeColor).frame(width: 5, height: 5).offset(x: -1, y: 2) } }
            .contentShape(Capsule())
        }
        .buttonStyle(PressScaleStyle())
        .overlay(alignment: .bottom) {
            // The name appears straight away, so nobody has to guess what an icon means.
            if hover, !named {
                Text(tab.title).font(.system(size: 11, weight: .semibold)).fixedSize().foregroundStyle(.black)
                    .padding(.horizontal, 8).frame(height: 19).background(Capsule().fill(.white.opacity(0.94)))
                    .offset(y: 23).allowsHitTesting(false).transition(.opacity.combined(with: .offset(y: -3)))
            }
        }
        .zIndex(hover ? 1 : 0)
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.14), value: hover)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
    private var badge: Bool {
        guard !selected else { return false }
        switch tab {
        case .focus: return Activities.shared.hasTimer
        case .shelf: return !Activities.shared.files.isEmpty
        case .today: return LiveCenter.shared.alarmRinging || !LiveCenter.shared.activities.isEmpty || LiveCenter.shared.alarmDate != nil
        case .media: return MediaModel.shared.playing
        default: return false
        }
    }
    private var badgeColor: Color {
        switch tab {
        case .today: return LiveCenter.shared.alarmRinging ? Ink.alarm : Ink.focus
        case .media: return MediaModel.shared.accent
        default: return Ink.focus
        }
    }
}

/// Battery and connected headphones; opens the Devices card.
struct StatusButton: View {
    let selected: Bool
    @State private var hover = false
    var body: some View {
        let sys = SystemModel.shared
        let audio = DevicesModel.shared.connectedAudio
        Button { IslandModel.shared.select(selected ? .media : .devices) } label: {
            HStack(spacing: 6) {
                if let audio {
                    Image(systemName: audio.symbol).font(.system(size: 11, weight: .semibold))
                        .help(audio.name + (audio.lowest.map { " · \($0)%" } ?? ""))
                }
                if sys.hasBattery {
                    let tint = sys.batteryLevel <= 20 && !sys.plugged ? Color.red : (sys.plugged ? Ink.focus : nil)
                    Text("\(sys.batteryLevel)%").monospacedDigit().lineLimit(1).fixedSize()
                        .foregroundStyle(audio == nil ? (selected ? Ink.primary : Ink.secondary) : tint ?? (selected ? Ink.primary : Ink.secondary))
                    // With headphones on there's only room for one picture, so the number carries the colour.
                    if audio == nil {
                        Image(systemName: sys.batterySymbol).font(.system(size: 12)).symbolRenderingMode(.hierarchical).foregroundStyle(tint ?? Ink.secondary)
                    }
                } else if audio == nil {
                    Image(systemName: "headphones").font(.system(size: 11, weight: .semibold))
                }
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(selected ? Ink.primary : Ink.secondary)
            .padding(.horizontal, 9).frame(height: 30)
            .background(Capsule().fill(selected ? Ink.selected : (hover ? Ink.fillHover : Ink.well)))
            .contentShape(Capsule())
        }
        .buttonStyle(PressScaleStyle())
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.14), value: hover)
        .help("Devices and battery")
        .accessibilityLabel("Devices and battery")
    }
}

struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(Motion.snappy, value: configuration.isPressed)
    }
}

