import SwiftUI

struct HUDCompactView: View {
    @ObservedObject var module: HUDModule

    private var volume: HUDVolumeSnapshot { module.volume }
    private var brightness: HUDBrightnessSnapshot { module.brightness }

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: volumeIcon)
                .foregroundStyle(MorganizerTheme.ColorToken.accent)
                .font(.system(size: 10, weight: .semibold))
            Text(HUDCompactFormatting.percentText(volume))
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
            Image(systemName: "sun.max.fill")
                .foregroundStyle(MorganizerTheme.ColorToken.accent)
                .font(.system(size: 10, weight: .semibold))
            Text(HUDCompactFormatting.percentText(brightness))
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.65)
    }

    private var volumeIcon: String {
        HUDCompactFormatting.volumeIcon(volume)
    }
}

struct HUDCompactLiveLeading: View {
    @ObservedObject var module: HUDModule

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: HUDCompactFormatting.volumeIcon(module.volume))
                .foregroundStyle(MorganizerTheme.ColorToken.accent)
                .font(.system(size: 10, weight: .semibold))
            Text(HUDCompactFormatting.percentText(module.volume))
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
        }
        .accessibilityLabel("Volume")
    }
}

struct HUDCompactLiveTrailing: View {
    @ObservedObject var module: HUDModule

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "sun.max.fill")
                .foregroundStyle(MorganizerTheme.ColorToken.accent)
                .font(.system(size: 10, weight: .semibold))
            Text(HUDCompactFormatting.percentText(module.brightness))
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
        }
        .accessibilityLabel("Brightness")
    }
}

enum HUDCompactFormatting {
    static func percentText(_ volume: HUDVolumeSnapshot) -> String {
        volume.canControl ? "\(volume.effectivePercent)%" : "—"
    }

    static func percentText(_ brightness: HUDBrightnessSnapshot) -> String {
        brightness.canControl ? "\(brightness.displayPercent)%" : "—"
    }

    static func oneLineSummary(volume: HUDVolumeSnapshot, brightness: HUDBrightnessSnapshot) -> String {
        "\(percentText(volume)) · \(percentText(brightness))"
    }

    static func volumeIcon(_ volume: HUDVolumeSnapshot) -> String {
        if volume.isMuted || volume.effectivePercent == 0 {
            return "speaker.slash.fill"
        }
        if volume.effectivePercent < 35 {
            return "speaker.wave.1.fill"
        }
        if volume.effectivePercent < 70 {
            return "speaker.wave.2.fill"
        }
        return "speaker.wave.3.fill"
    }
}

struct HUDExpandedView: View {
    @ObservedObject var module: HUDModule

    var body: some View {
        let volume = module.volume
        let brightness = module.brightness
        VStack(spacing: 16) {
            HUDLevelControl(
                title: "Volume",
                icon: volume.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                percent: volume.effectivePercent,
                available: volume.canControl,
                value: Binding(
                    get: { module.volume.isMuted ? 0 : module.volume.scalar },
                    set: { module.setVolumeScalar($0) }
                ),
                muted: volume.isMuted,
                toggleMute: { module.toggleMute() }
            )
            HUDLevelControl(
                title: "Brightness",
                icon: "sun.max.fill",
                percent: brightness.displayPercent,
                available: brightness.canControl,
                value: Binding(
                    get: { module.brightness.scalar },
                    set: { module.setBrightnessScalar($0) }
                )
            )
            .help(brightness.canControl
                ? "Adjust built-in display brightness"
                : "Brightness control is not available on this display configuration.")
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct HUDLevelControl: View {
    let title: String
    let icon: String
    let percent: Int
    let available: Bool
    @Binding var value: Float
    var muted = false
    var toggleMute: (() -> Void)?
    @GestureState private var dragValue: Float?
    @State private var hovering = false

    var body: some View {
        VStack(spacing: 9) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .frame(width: 22)
                Text(title)
                Spacer()
                if available, let toggleMute {
                    Button(muted ? "Unmute" : "Mute", action: toggleMute)
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                        .controlSize(.small)
                        .font(.system(size: 12, weight: .medium))
                }
                Text(available ? "\(dragValue.map { Int(($0 * 100).rounded()) } ?? percent)%" : "Unavailable")
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                    .frame(minWidth: 48, alignment: .trailing)
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(.white)
            .frame(height: 24)
            track
                .disabled(!available)
                .opacity(available ? 1 : 0.5)
        }
    }

    private var track: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let level = available ? CGFloat(dragValue ?? value) : 0
            let position = min(width, max(0, level * width))
            ZStack(alignment: .leading) {
                Color.white.opacity(hovering ? 0.2 : 0.13)
                LinearGradient(colors: [.white, .white.opacity(0.84)], startPoint: .top, endPoint: .bottom)
                    .frame(width: position)
                if position > 20 {
                    Capsule()
                        .fill(.black.opacity(dragValue == nil ? 0.28 : 0.55))
                        .frame(width: 3, height: 14)
                        .offset(x: position - 12)
                }
            }
            .clipShape(Capsule())
            .overlay { Capsule().strokeBorder(MorganizerTheme.specularBorder, lineWidth: 0.5) }
            .contentShape(Rectangle())
            .onHover { hovering = $0 && available }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($dragValue) { drag, state, _ in
                        state = Float(min(1, max(0, drag.location.x / max(1, width))))
                    }
                    .onChanged { drag in
                        value = Float(min(1, max(0, drag.location.x / max(1, width))))
                    }
            )
        }
        .frame(height: 34)
        .focusable()
        .onMoveCommand { direction in
            switch direction {
            case .left, .down: value = max(0, value - 0.05)
            case .right, .up: value = min(1, value + 0.05)
            default: break
            }
        }
        .accessibilityRepresentation {
            Slider(value: $value, in: 0 ... 1) { Text(title) }
        }
    }
}
