import AppKit
import SwiftUI
import UniformTypeIdentifiers


// MARK: - Compact

struct CompactContent: View {
    var body: some View {
        let model = IslandModel.shared
        let kind = model.compactKind
        let wing = model.wing(for: kind)
        HStack(spacing: 0) {
            HStack(spacing: 0) { leading(kind); Spacer(minLength: 0) }
                .padding(.leading, 10).frame(width: wing)
            center(kind).frame(width: model.geometry.baseWidth)
            HStack(spacing: 0) { Spacer(minLength: 0); trailing(kind) }
                .padding(.trailing, 10).frame(width: wing)
        }
        .padding(.horizontal, model.flare)
        .frame(height: model.targetSize.height)
        .foregroundStyle(Ink.primary)
        .background {
            if kind == .hud, model.hud == .battery, model.hudCharging, P.livingLightPower {
                LiquidLevel(level: model.hudValue).transition(.opacity)
            }
        }
        .clipped()
        .animation(Motion.pick(Motion.morph), value: kind)
    }

    private var pop: AnyTransition { .scale(scale: 0.4).combined(with: .opacity) }

    @ViewBuilder private func leading(_ kind: CompactKind) -> some View {
        let media = MediaModel.shared
        switch kind {
        case .media:
            // The cover says what's playing; the app icon stands in when there's no real artwork.
            if let art = media.artwork, !media.artworkIsIcon {
                ArtworkView(image: art, size: 18, radius: 4.5, badge: false).transition(pop)
            } else {
                AppIconView(icon: media.appIcon, fallback: media.artwork, size: 17).transition(pop)
            }
        case .hud:
            Image(systemName: hudSymbol, variableValue: IslandModel.shared.hud == .volume ? IslandModel.shared.hudValue : nil).font(.system(size: 12, weight: .semibold))
                .contentTransition(.symbolEffect(.replace)).frame(width: 20).transition(pop)
        case .timer:
            ProgressRing(progress: Activities.shared.progress, tint: Ink.focus, lineWidth: 2.4).frame(width: 14, height: 14).transition(pop)
        case .activity:
            if let a = LiveCenter.shared.activities.first {
                Image(systemName: a.symbol).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(Ink.focus).transition(pop)
            }
        case .alarm:
            Image(systemName: "alarm.fill").font(.system(size: 12, weight: .semibold)).foregroundStyle(Ink.alarm)
                .symbolEffect(.pulse, options: .repeating)
        case .drop:
            DropCompactLeading().transition(pop)
        case .meeting:
            Image(systemName: "calendar").font(.system(size: 11.5, weight: .semibold)).foregroundStyle(CalendarModel.shared.color).transition(pop)
        case .task:
            Image(systemName: "circle").font(.system(size: 11, weight: .semibold)).foregroundStyle(Ink.focus)
        case .shelf:
            Image(systemName: "tray.full.fill").font(.system(size: 11.5, weight: .semibold)).foregroundStyle(Ink.secondary)
        case .privacy:
            if IslandModel.shared.geometry.hasNotch {
                Image(systemName: "eye.slash.fill").font(.system(size: 10.5, weight: .semibold)).foregroundStyle(Ink.tertiary)
            }
        case .idle:
            EmptyView()
        }
    }

    @ViewBuilder private func trailing(_ kind: CompactKind) -> some View {
        let model = IslandModel.shared
        switch kind {
        case .media:
            Waveform(playing: MediaModel.shared.playing, color: MediaModel.shared.accent).frame(width: 16, height: 12).transition(pop)
        case .hud:
            if model.hud == .battery {
                Text("\(Int((model.hudValue * 100).rounded()))%").font(.system(size: 12, weight: .semibold, design: .rounded)).monospacedDigit()
                    .foregroundStyle(model.hudCharging ? Ink.focus : Ink.primary)
            } else {
                HUDBar(value: model.hudValue).frame(width: 34, height: 4)
            }
        case .timer:
            Text(Activities.shared.completed ? "Done" : Activities.shared.timerText)
                .font(.system(size: 12, weight: .semibold, design: .rounded)).monospacedDigit()
                .foregroundStyle(Activities.shared.paused > 0 ? Ink.secondary : Ink.focus)
                .contentTransition(.numericText(countsDown: true))
        case .activity:
            if let a = LiveCenter.shared.activities.first {
                Text(a.shortValue).font(.system(size: 12, weight: .semibold, design: .rounded)).monospacedDigit().lineLimit(1)
                    .foregroundStyle(Ink.focus).contentTransition(.numericText())
            }
        case .alarm:
            Waveform(playing: true, color: Ink.alarm, bars: 3).frame(width: 14, height: 12)
        case .task:
            if model.geometry.hasNotch {
                Text(Activities.shared.task).font(.system(size: 12, weight: .medium)).lineLimit(1).foregroundStyle(Ink.secondary)
            } else {
                Button { withAnimation(Motion.smooth) { Activities.shared.taskPinned = false } } label: {
                    Image(systemName: "checkmark").font(.system(size: 9.5, weight: .bold))
                }.buttonStyle(IconButtonStyle(size: 18)).help("Done")
            }
        case .drop:
            DropCompactTrailing().transition(pop)
        case .meeting:
            Text(CalendarModel.shared.minutesAway.map { $0 == 0 ? "Now" : "\($0)m" } ?? "").font(.system(size: 12, weight: .semibold, design: .rounded)).monospacedDigit()
                .foregroundStyle(Ink.secondary).contentTransition(.numericText(countsDown: true))
        case .shelf:
            Text("\(Activities.shared.files.count)").font(.system(size: 12, weight: .semibold)).monospacedDigit().foregroundStyle(Ink.secondary)
        case .idle, .privacy:
            EmptyView()
        }
    }

    @ViewBuilder private func center(_ kind: CompactKind) -> some View {
        let model = IslandModel.shared
        if model.geometry.hasNotch {
            Color.clear
        } else {
            switch kind {
            case .privacy:
                Image(systemName: "eye.slash.fill").font(.system(size: 10, weight: .semibold)).foregroundStyle(Ink.tertiary)
            case .task:
                Text(Activities.shared.task).font(.system(size: 12, weight: .medium)).lineLimit(1).foregroundStyle(Ink.primary).padding(.horizontal, 4)
            case .meeting:
                Text(CalendarModel.shared.title ?? "").font(.system(size: 12, weight: .medium)).lineLimit(1).foregroundStyle(Ink.primary).padding(.horizontal, 4)
            case .idle where P.idleClock:
                TimelineView(.everyMinute) { ctx in
                    Text(ctx.date, format: .dateTime.hour().minute()).font(.system(size: 12, weight: .semibold)).monospacedDigit().foregroundStyle(Ink.secondary)
                }
            default:
                Color.clear
            }
        }
    }

    private var hudSymbol: String {
        let model = IslandModel.shared
        switch model.hud {
        case .volume:
            if SystemModel.shared.muted || model.hudValue < 0.001 { return "speaker.slash.fill" }
            return "speaker.wave.3.fill"
        case .brightness: return model.hudValue < 0.5 ? "sun.min.fill" : "sun.max.fill"
        case .battery: return model.hudCharging ? "bolt.fill" : SystemModel.shared.batterySymbol
        case .none: return "circle"
        }
    }
}

struct HUDBar: View {
    var value: Double
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.2))
                Capsule().fill(Color.white).frame(width: max(4, geo.size.width * max(0, min(1, value))))
            }
        }
        .animation(.interactiveSpring(response: 0.18, dampingFraction: 0.86), value: value)
        .accessibilityLabel("Level \(Int(value * 100)) percent")
    }
}

