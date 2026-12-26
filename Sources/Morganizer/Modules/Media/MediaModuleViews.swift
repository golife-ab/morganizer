import SwiftUI

struct MediaCompactView: View {
    @ObservedObject var module: MediaModule

    private var snapshot: NowPlayingSnapshot { module.nowPlaying }

    var body: some View {
        HStack(spacing: MorganizerTheme.Spacing.xxs) {
            MediaArtwork(image: module.artwork, size: 16, radius: 4) {
                Image(systemName: snapshot.isPlaying ? "waveform" : "music.note")
                    .foregroundStyle(MorganizerTheme.ColorToken.accent)
                    .font(.system(size: 11, weight: .semibold))
            }
            Text(snapshot.isIdle ? "Media" : snapshot.title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .truncationMode(.tail)
                .minimumScaleFactor(0.7)
        }
    }
}

struct MediaCompactLiveLeading: View {
    @ObservedObject var module: MediaModule

    var body: some View {
        MediaArtwork(image: module.artwork, size: 18, radius: 4) {
            Image(systemName: "music.note")
                .foregroundStyle(MorganizerTheme.ColorToken.accent)
                .font(.system(size: 11, weight: .semibold))
        }
        .accessibilityHidden(true)
    }
}

struct MediaCompactLiveTrailing: View {
    @ObservedObject var module: MediaModule

    var body: some View {
        MediaEqualizerBars()
    }
}

struct MediaEqualizerBars: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.25, paused: reduceMotion)) { timeline in
            let phase = reduceMotion ? 0.0 : timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                let barWidth: CGFloat = 2.5
                let spacing: CGFloat = 2
                let totalWidth = barWidth * 3 + spacing * 2
                let originX = (size.width - totalWidth) / 2
                for index in 0..<3 {
                    let height = barHeight(index: index, phase: phase)
                    let x = originX + CGFloat(index) * (barWidth + spacing)
                    let y = (size.height - height) / 2
                    let rect = CGRect(x: x, y: y, width: barWidth, height: height)
                    context.fill(
                        Path(roundedRect: rect, cornerRadius: barWidth / 2),
                        with: .color(Color.white.opacity(0.86))
                    )
                }
            }
            .frame(width: 14, height: 14)
        }
        .accessibilityLabel("Playing")
    }

    private func barHeight(index: Int, phase: TimeInterval) -> CGFloat {
        if reduceMotion {
            return [7, 11, 8][index]
        }
        let wave = sin(phase * 6.2 + Double(index) * 1.3)
        return 5 + CGFloat((wave + 1) / 2) * 8
    }
}

struct MediaExpandedView: View {
    @ObservedObject var module: MediaModule

    private var snapshot: NowPlayingSnapshot { module.nowPlaying }
    private var devices: [AudioOutputDevice] { module.outputDevices }

    var body: some View {
        HStack(spacing: 20) {
            MediaArtwork(image: module.artwork, size: 144, radius: 18) {
                HorizonArtwork()
            }
            VStack(alignment: .leading, spacing: 0) {
                metadata
                Spacer(minLength: 8)
                HStack(spacing: 12) {
                    transportRow
                    Spacer(minLength: 0)
                    outputPicker
                }
            }
            .frame(height: 136)
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var metadata: some View {
        VStack(alignment: .leading, spacing: 5) {
            if !snapshot.isIdle {
                Label(clientLabel, systemImage: snapshot.isPlaying ? "waveform" : "pause.fill")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(MorganizerTheme.ColorToken.accent)
            }
            Text(snapshot.title)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
            if snapshot.isIdle {
                Text("Play music in a supported app to control it here.")
                    .lineLimit(2)
            } else {
                Text([snapshot.artist, snapshot.album].filter { !$0.isEmpty }.joined(separator: " · "))
                    .lineLimit(1)
                    .help([snapshot.artist, snapshot.album].joined(separator: " · "))
            }
        }
        .font(.system(size: 14))
        .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
    }

    private var clientLabel: String {
        switch snapshot.client {
        case .music: return "Music"
        case .streaming: return "Streaming"
        }
    }

    private var transportRow: some View {
        HStack(spacing: 8) {
            transportButton("backward.fill", "Previous track") {
                module.skipBackward()
            }
            transportButton(
                snapshot.isPlaying ? "pause.fill" : "play.fill",
                snapshot.isPlaying ? "Pause" : "Play",
                primary: true
            ) {
                module.togglePlayPause()
            }
            transportButton("forward.fill", "Next track") {
                module.skipForward()
            }
        }
        .disabled(snapshot.isIdle)
    }

    private func transportButton(
        _ symbol: String, _ label: String, primary: Bool = false, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(primary ? Color.black : Color.white)
                .frame(width: primary ? 48 : 38, height: 48)
                .background(primary ? Color.white : Color.clear, in: Circle())
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .help(label)
    }

    private var outputPicker: some View {
        HStack(spacing: 6) {
            Image(systemName: "airplayaudio")
            if devices.isEmpty {
                Text("No output devices found")
            } else {
                Picker("Audio output", selection: bindingForSelectedDevice) {
                    ForEach(devices) { device in
                        Text(device.name)
                            .tag(device.id)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .buttonStyle(.borderless)
                .help(devices.first(where: \.isDefault)?.name ?? "Audio output")
            }
        }
        .lineLimit(1)
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
        .frame(maxWidth: 190, alignment: .trailing)
    }

    private var bindingForSelectedDevice: Binding<UInt32> {
        Binding(
            get: {
                devices.first(where: { $0.isDefault })?.id ?? devices.first?.id ?? 0
            },
            set: { newValue in
                module.selectOutputDevice(id: newValue)
            }
        )
    }
}

private struct MediaArtwork<Placeholder: View>: View {
    let image: NSImage?
    let size: CGFloat
    let radius: CGFloat
    @ViewBuilder let placeholder: () -> Placeholder
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fill)
                    .id(ObjectIdentifier(image))
                    .transition(.opacity)
            } else {
                placeholder()
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: image.map(ObjectIdentifier.init))
        .accessibilityHidden(true)
    }
}

private struct HorizonArtwork: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [
                Color(red: 0.22, green: 0.18, blue: 0.55),
                Color(red: 0.77, green: 0.45, blue: 0.78),
                Color(red: 1, green: 0.65, blue: 0.46)
            ], startPoint: .topLeading, endPoint: .bottom)
            Circle()
                .fill(Color(red: 1, green: 0.9, blue: 0.74))
                .frame(width: 58, height: 58)
                .shadow(color: .orange.opacity(0.65), radius: 18)
                .offset(x: 16, y: -14)
            Canvas { context, size in
                for index in 0..<28 {
                    let t = CGFloat(index) / 27
                    let y = size.height * (0.48 + 0.55 * t)
                    var wave = Path()
                    wave.move(to: CGPoint(x: 0, y: y))
                    wave.addCurve(
                        to: CGPoint(x: size.width, y: y - 16),
                        control1: CGPoint(x: 54, y: y + 80 - 160 * t),
                        control2: CGPoint(x: 102, y: y - 68 + 148 * t)
                    )
                    wave.addLine(to: CGPoint(x: size.width, y: size.height))
                    wave.addLine(to: CGPoint(x: 0, y: size.height))
                    wave.closeSubpath()
                    context.fill(wave, with: .color(Color(
                        hue: 0.72 - 0.12 * Double(t), saturation: 0.64,
                        brightness: 0.68 - 0.52 * Double(t)
                    )))
                    context.stroke(wave, with: .color(.white.opacity(0.22)), lineWidth: 0.6)
                }
            }
        }
    }
}

struct MediaSettingsView: View {
    let pollInterval: TimeInterval

    var body: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.sm) {
            Text("Media")
                .font(.headline)
            Text("Control a running music player and switch the system audio output.")
                .font(.subheadline)
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
            Text("Refresh interval: \(Int(pollInterval))s")
                .font(.caption)
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
