import Combine
import Foundation
import SwiftUI

public final class MediaModule: MorganizerModule {
    public let id = "media"
    public let title = "Media"
    public let systemImage = "music.note"
    @Published public var isEnabled = true
    public var showsCompactLiveActivity: Bool { nowPlaying.isPlaying }
    public var compactLiveActivityRank: Int { 30 }

    @Published private(set) var nowPlaying = NowPlayingSnapshot.idle
    @Published private(set) var outputDevices: [AudioOutputDevice] = []

    private let probe: NowPlayingProbe
    private let audioCatalog: AudioOutputCatalog
    private var pollTimer: Timer?
    private let pollInterval: TimeInterval
    private let workQueue = DispatchQueue(label: "se.golife.morganizer.media.work", qos: .utility)
    private let refreshLock = NSLock()
    private var refreshInFlight = false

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
        MediaCompactView(module: self)
    }

    public func expandedContent() -> some View {
        MediaExpandedView(module: self)
    }

    public func settingsContent() -> some View {
        MediaSettingsView(pollInterval: pollInterval)
    }

    func refresh() {
        refreshLock.lock()
        guard !refreshInFlight else {
            refreshLock.unlock()
            return
        }
        refreshInFlight = true
        refreshLock.unlock()

        workQueue.async { [weak self] in
            guard let self else { return }
            let snapshot = self.probe.currentSnapshot()
            let devices = self.audioCatalog.listDevices()
            DispatchQueue.main.async {
                self.nowPlaying = snapshot
                self.outputDevices = devices
                self.refreshLock.lock()
                self.refreshInFlight = false
                self.refreshLock.unlock()
            }
        }
    }

    func togglePlayPause() {
        let snapshot = nowPlaying
        guard !snapshot.isIdle else { return }
        workQueue.async { [weak self] in
            self?.probe.togglePlayPause(snapshot: snapshot)
            self?.refresh()
        }
    }

    func skipForward() {
        let snapshot = nowPlaying
        guard !snapshot.isIdle else { return }
        workQueue.async { [weak self] in
            self?.probe.nextTrack(snapshot: snapshot)
            self?.refresh()
        }
    }

    func skipBackward() {
        let snapshot = nowPlaying
        guard !snapshot.isIdle else { return }
        workQueue.async { [weak self] in
            self?.probe.previousTrack(snapshot: snapshot)
            self?.refresh()
        }
    }

    func selectOutputDevice(id: UInt32) {
        workQueue.async { [weak self] in
            guard let self, self.audioCatalog.setDefaultOutput(deviceID: id) else { return }
            self.refresh()
        }
    }
}