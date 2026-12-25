import AppKit
import SwiftUI
import UniformTypeIdentifiers


// MARK: - Now Playing

struct MediaCard: View {
    var body: some View {
        let media = MediaModel.shared, compact = IslandModel.shared.compact
        if !media.active {
            EmptyCard(symbol: "music.note", title: media.error ?? "Nothing playing",
                      detail: "Play something in Music, Spotify, Podcasts or your browser.",
                      actionTitle: media.error == nil ? nil : "Reconnect", action: { MediaEngine.shared.retry() })
        } else {
            VStack(spacing: compact ? 7 : 12) {
                // Artwork, then title and artist held together as one unit.
                HStack(alignment: .center, spacing: 14) {
                    Button { media.openApp() } label: {
                        ArtworkView(image: media.artwork, appIcon: media.appIcon, size: compact ? 48 : 60, radius: compact ? 11 : 13, badge: !media.artworkIsIcon, glow: !media.artworkIsIcon)
                    }
                    .buttonStyle(HoverLiftStyle())
                    .help("Open \(media.appName)")
                    VStack(alignment: .leading, spacing: 2) {
                        Text(media.displayTitle)
                            .font(.system(size: 15, weight: .semibold)).tracking(-0.2)
                            .lineLimit(1).truncationMode(.tail)
                        HStack(spacing: 5) {
                            Text(media.displayArtist).lineLimit(1).truncationMode(.tail)
                            if !media.album.isEmpty && media.album != media.title {
                                Text("·").foregroundStyle(Ink.quaternary)
                                Text(media.album).lineLimit(1).truncationMode(.tail).foregroundStyle(Ink.tertiary).layoutPriority(-1)
                            }
                        }
                        .font(.system(size: 13)).foregroundStyle(Ink.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Waveform(playing: media.playing, color: media.accent).frame(width: 20, height: 16).opacity(media.playing ? 1 : 0.45)
                }
                ScrubberRow()
                ControlsRow()
                if let other = SecondPlayer.shared.shown {
                    SecondPlayerRow(track: other).transition(.opacity.combined(with: .offset(y: 6)))
                }
            }
        }
    }
}

/// Lifts slightly on hover and dips on press — for artwork and tiles.
struct HoverLiftStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { HoverLiftBody(configuration: configuration) }
}
struct HoverLiftBody: View {
    let configuration: ButtonStyleConfiguration
    @State private var hover = false
    var body: some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : (hover ? 1.035 : 1))
            .shadow(color: .black.opacity(hover ? 0.35 : 0), radius: 8, y: 4)
            .animation(Motion.snappy, value: configuration.isPressed)
            .animation(Motion.snappy, value: hover)
            .onHover { hover = $0 }
    }
}

/// Volume on the left, transport in the centre, output on the right — the
/// same arrangement as the Now Playing module in Control Center.
struct ControlsRow: View {
    var body: some View {
        ZStack {
            HStack {
                VolumeControl()
                Spacer()
                OutputPicker()
            }
            TransportRow()
        }
        .frame(height: 38)
    }
}

struct TransportRow: View {
    var body: some View {
        let media = MediaModel.shared
        HStack(spacing: 14) {
            Button { media.supportsSkip15 ? media.scrub(to: max(0, media.elapsed() - 15)) : MediaEngine.shared.previous() } label: {
                Image(systemName: media.supportsSkip15 ? "gobackward.15" : "backward.fill").font(.system(size: 16, weight: .semibold))
            }
            .buttonStyle(IconButtonStyle(size: 34)).disabled(!media.canSkip)
            .accessibilityLabel(media.supportsSkip15 ? "Back 15 seconds" : "Previous")
            Button { MediaEngine.shared.toggle(); haptic() } label: {
                Image(systemName: media.playing ? "pause.fill" : "play.fill").font(.system(size: 23, weight: .semibold))
                    .contentTransition(.symbolEffect(.replace.offUp))
            }
            .buttonStyle(IconButtonStyle(size: 38))
            .keyboardShortcut(.space, modifiers: [])
            .accessibilityLabel(media.playing ? "Pause" : "Play")
            Button { media.supportsSkip15 ? media.scrub(to: min(media.duration, media.elapsed() + 15)) : MediaEngine.shared.next() } label: {
                Image(systemName: media.supportsSkip15 ? "goforward.15" : "forward.fill").font(.system(size: 16, weight: .semibold))
            }
            .buttonStyle(IconButtonStyle(size: 34)).disabled(!media.canSkip)
            .accessibilityLabel(media.supportsSkip15 ? "Forward 15 seconds" : "Next")
        }
    }
}

struct ScrubberRow: View {
    @State private var scrubbing: Double?
    var body: some View {
        let media = MediaModel.shared
        if media.duration > 0 {
            let elapsed = scrubbing ?? media.elapsed(at: Ticker.shared.now)
            HStack(spacing: 10) {
                Text(clock(elapsed)).frame(width: 38, alignment: .leading)
                CapsuleSlider(value: elapsed / max(1, media.duration), tint: .white, label: "Playback position",
                              onChange: { scrubbing = $0 * media.duration },
                              onCommit: { media.scrub(to: $0 * media.duration); scrubbing = nil })
                    .animation(scrubbing == nil ? .linear(duration: 0.5) : nil, value: elapsed)
                Text("−" + clock(media.duration - elapsed)).frame(width: 42, alignment: .trailing)
            }
            .font(.system(size: 11, weight: .medium)).monospacedDigit().foregroundStyle(Ink.tertiary)
            .onAppear { Ticker.shared.acquire("island") }
            .onDisappear { Ticker.shared.release("island") }
        } else {
            HStack(spacing: 6) {
                Circle().fill(Color.red).frame(width: 6, height: 6)
                Text("LIVE").font(.system(size: 11, weight: .bold)).foregroundStyle(Ink.secondary)
                Spacer()
            }.frame(height: 14)
        }
    }
}

/// A speaker whose waves fill with the level, and a short slider beside it.
struct VolumeControl: View {
    var body: some View {
        let system = SystemModel.shared
        let silent = system.muted || system.volume < 0.001
        HStack(spacing: 6) {
            Button { SystemMonitor.shared.toggleMute(); haptic() } label: {
                Image(systemName: silent ? "speaker.slash.fill" : "speaker.wave.3.fill", variableValue: Double(system.volume))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(silent ? Ink.tertiary : Ink.secondary)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 18, alignment: .leading)
            }
            .buttonStyle(IconButtonStyle(size: 28))
            .disabled(!system.muteSupported && !system.volumeSupported)
            .accessibilityLabel(system.muted ? "Unmute" : "Mute")
            CapsuleSlider(value: silent ? 0 : Double(system.volume), tint: Color.white.opacity(0.9), label: "Volume",
                          onChange: { SystemMonitor.shared.setVolume(Float($0)) })
                .frame(width: 78)
                .disabled(!system.volumeSupported)
                .opacity(system.volumeSupported ? 1 : 0.4)
        }
        .help(system.volumeSupported ? "Volume \(Int(system.volume * 100))%" : (system.audioError ?? "This output has a fixed volume"))
    }
}

/// Where sound plays. A single glyph; the menu lists every output.
struct OutputPicker: View {
    @State private var hover = false
    var body: some View {
        let system = SystemModel.shared
        let current = system.outputs.first { $0.id == system.deviceID }
        Menu {
            Section("Output") {
                ForEach(system.outputs) { out in
                    Button {
                        Audio.setDefaultOutput(out.id); haptic()
                    } label: {
                        if out.id == system.deviceID { Label(out.name, systemImage: "checkmark") } else { Text(out.name) }
                    }
                }
            }
        } label: {
            Image(systemName: current?.symbol ?? "airplayaudio")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(hover ? Ink.primary : Ink.secondary)
                .frame(width: 28, height: 28)
                .background(Circle().fill(hover ? Ink.fillHover : .clear))
                .contentShape(Circle())
        }
        .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.14), value: hover)
        .help("Playing on \(system.deviceName)")
        .accessibilityLabel("Output: \(system.deviceName)")
    }
}

