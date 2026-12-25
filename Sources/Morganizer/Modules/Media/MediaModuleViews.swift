import SwiftUI

struct MediaCompactView: View {
    @ObservedObject var module: MediaModule

    private var snapshot: NowPlayingSnapshot { module.nowPlaying }

    var body: some View {
        HStack(spacing: MorganizerTheme.Spacing.xs) {
            Image(systemName: snapshot.isIdle ? "music.note" : (snapshot.isPlaying ? "waveform" : "pause.fill"))
                .foregroundStyle(MorganizerTheme.ColorToken.accent)
                .font(.system(size: 12, weight: .semibold))
            Text(snapshot.isIdle ? "Media" : snapshot.title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: MorganizerTheme.Size.compactPillMinWidth - MorganizerTheme.Size.iconButton)
        }
    }
}

struct MediaExpandedView: View {
    @ObservedObject var module: MediaModule

    private var snapshot: NowPlayingSnapshot { module.nowPlaying }
    private var devices: [AudioOutputDevice] { module.outputDevices }

    var body: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.md) {
            nowPlayingCard
            transportRow
            outputPicker
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var nowPlayingCard: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.xs) {
            Text(snapshot.isIdle ? "Now Playing" : snapshot.title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .truncationMode(.tail)
            if snapshot.isIdle {
                Text("Open Music or Spotify to control playback from the island.")
                    .font(.system(size: 12))
                    .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
            } else {
                Text(snapshot.artist)
                    .font(.system(size: 13))
                    .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                    .lineLimit(1)
                    .truncationMode(.tail)
                if !snapshot.album.isEmpty {
                    Text(snapshot.album)
                        .font(.system(size: 11))
                        .foregroundStyle(MorganizerTheme.ColorToken.secondaryText.opacity(0.85))
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                Text(clientLabel)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(MorganizerTheme.ColorToken.accent.opacity(0.9))
            }
        }
        .padding(MorganizerTheme.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: MorganizerTheme.Radius.button, style: .continuous)
                .fill(MorganizerTheme.ColorToken.tabSelected)
        )
    }

    private var clientLabel: String {
        switch snapshot.client {
        case .music: return "Music"
        case .spotify: return "Spotify"
        }
    }

    private var transportRow: some View {
        HStack(spacing: MorganizerTheme.Spacing.md) {
            IconButton(systemImage: "backward.fill", accessibilityLabel: "Previous track") {
                module.skipBackward()
            }
            .disabled(snapshot.isIdle)

            IconButton(
                systemImage: snapshot.isPlaying ? "pause.fill" : "play.fill",
                accessibilityLabel: snapshot.isPlaying ? "Pause" : "Play"
            ) {
                module.togglePlayPause()
            }
            .disabled(snapshot.isIdle)

            IconButton(systemImage: "forward.fill", accessibilityLabel: "Next track") {
                module.skipForward()
            }
            .disabled(snapshot.isIdle)
            Spacer(minLength: 0)
        }
    }

    private var outputPicker: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.xs) {
            Text("Audio output")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
            if devices.isEmpty {
                Text("No output devices found")
                    .font(.system(size: 12))
                    .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
            } else {
                Picker("Audio output", selection: bindingForSelectedDevice) {
                    ForEach(devices) { device in
                        Text(device.isDefault ? "\(device.name) (default)" : device.name)
                            .tag(device.id)
                    }
                }
                .labelsHidden()
            }
        }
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

struct MediaSettingsView: View {
    let pollInterval: TimeInterval

    var body: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.sm) {
            Text("Media")
                .font(.headline)
            Text("Uses Music, Spotify, and system audio output APIs. Playback control requires the corresponding app to be running.")
                .font(.subheadline)
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
            Text("Refresh interval: \(Int(pollInterval))s")
                .font(.caption)
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}