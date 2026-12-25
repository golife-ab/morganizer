import Combine
import Foundation
import SwiftUI

public final class MediaModule: MorganizerModule {
    public let id = "media"
    public let title = "Media"
    public let systemImage = "music.note"
    @Published public var isEnabled = true

    @Published private(set) var nowPlaying = NowPlayingSnapshot.idle
    @Published private(set) var outputDevices: [AudioOutputDevice] = []

    private let probe: NowPlayingProbe
    private let audioCatalog: AudioOutputCatalog
    private var pollTimer: Timer?
    private let pollInterval: TimeInterval

    public init(
        probe: NowPlayingProbe = NowPlayingProbe(),
        audioCatalog: AudioOutputCatalog = AudioOutputCatalog(),
        pollInterval: TimeInterval = 2.0
    ) {
        self.probe = probe
        self.audioCatalog = audioCatalog
        self.pollInterval = pollInterval
    }

    public func start() {
        guard pollTimer == nil else { return }
        refresh()
        let timer = Timer.scheduledTimer(withTimeInterval: pollInterval, repeats: true) { [weak self] _ in
            self?.refresh()
        }
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
    }

    public func stop() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    public func compactContent() -> some View {
        MediaCompactView(snapshot: nowPlaying)
    }

    public func expandedContent() -> some View {
        MediaExpandedView(
            snapshot: nowPlaying,
            devices: outputDevices,
            onPlayPause: { [weak self] in self?.togglePlayPause() },
            onNext: { [weak self] in self?.skipForward() },
            onPrevious: { [weak self] in self?.skipBackward() },
            onSelectDevice: { [weak self] id in self?.selectOutputDevice(id: id) }
        )
    }

    public func settingsContent() -> some View {
        MediaSettingsView(pollInterval: pollInterval)
    }

    func refresh() {
        nowPlaying = probe.currentSnapshot()
        outputDevices = audioCatalog.listDevices()
    }

    func togglePlayPause() {
        guard !nowPlaying.isIdle else { return }
        probe.togglePlayPause(snapshot: nowPlaying)
        refresh()
    }

    func skipForward() {
        guard !nowPlaying.isIdle else { return }
        probe.nextTrack(snapshot: nowPlaying)
        refresh()
    }

    func skipBackward() {
        guard !nowPlaying.isIdle else { return }
        probe.previousTrack(snapshot: nowPlaying)
        refresh()
    }

    func selectOutputDevice(id: UInt32) {
        guard audioCatalog.setDefaultOutput(deviceID: id) else { return }
        refresh()
    }
}