import SwiftUI

struct HUDCompactView: View {
    @ObservedObject var module: HUDModule

    private var volume: HUDVolumeSnapshot { module.volume }
    private var brightness: HUDBrightnessSnapshot { module.brightness }

    var body: some View {
        HStack(spacing: MorganizerTheme.Spacing.xxs) {
            Image(systemName: volumeIcon)
                .foregroundStyle(MorganizerTheme.ColorToken.accent)
                .font(.system(size: 11, weight: .semibold))
            Text(HUDCompactFormatting.percentText(volume))
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
            Text("·")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
            Image(systemName: "sun.max.fill")
                .foregroundStyle(MorganizerTheme.ColorToken.accent)
                .font(.system(size: 11, weight: .semibold))
            Text(HUDCompactFormatting.percentText(brightness))
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
        }
        .lineLimit(1)
        .fixedSize(horizontal: true, vertical: false)
    }

    private var volumeIcon: String {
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
}

struct HUDExpandedView: View {
    @ObservedObject var module: HUDModule

    var body: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.md) {
            HUDVolumeControlCard(module: module)
            HUDBrightnessControlCard(module: module)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct HUDVolumeControlCard: View {
    @ObservedObject var module: HUDModule

    private var volume: HUDVolumeSnapshot { module.volume }

    var body: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.sm) {
            HStack {
                Label("Volume", systemImage: "speaker.wave.2.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                Spacer()
                Text(volume.canControl ? "\(volume.effectivePercent)%" : "Unavailable")
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                muteButton
            }
            Slider(
                value: Binding(
                    get: { Double(volume.scalar) },
                    set: { module.setVolumeScalar(Float($0)) }
                ),
                in: 0 ... 1
            )
            .disabled(!volume.canControl)
        }
        .padding(MorganizerTheme.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: MorganizerTheme.Radius.button, style: .continuous)
                .fill(MorganizerTheme.ColorToken.tabSelected)
        )
    }

    @ViewBuilder
    private var muteButton: some View {
        if volume.canControl {
            IconButton(systemImage: volume.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill", accessibilityLabel: volume.isMuted ? "Unmute" : "Mute") {
                module.toggleMute()
            }
        }
    }
}

private struct HUDBrightnessControlCard: View {
    @ObservedObject var module: HUDModule

    private var brightness: HUDBrightnessSnapshot { module.brightness }

    var body: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.sm) {
            HStack {
                Label("Brightness", systemImage: "sun.max.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                Spacer()
                Text(brightness.canControl ? "\(brightness.displayPercent)%" : "Unavailable")
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
            }
            Slider(
                value: Binding(
                    get: { Double(brightness.scalar) },
                    set: { module.setBrightnessScalar(Float($0)) }
                ),
                in: 0 ... 1
            )
            .disabled(!brightness.canControl)
            Text(brightness.canControl
                ? "Controls built-in display brightness via IOKit display parameters."
                : "Brightness control is not available on this display configuration.")
                .font(.system(size: 11))
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
        }
        .padding(MorganizerTheme.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: MorganizerTheme.Radius.button, style: .continuous)
                .fill(MorganizerTheme.ColorToken.tabSelected)
        )
    }
}