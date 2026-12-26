import AppKit
import Combine
import Foundation
import SwiftUI

public final class MediaModule: MorganizerModule {
    public let id = "media"
    public let title = "Media"
    public let systemImage = "music.note"
    @Published public var isEnabled = true
    public var runsOutsideExpandedIsland: Bool { true }
    public var showsCompactLiveActivity: Bool { nowPlaying.isPlaying }
    public var compactLiveActivityRank: Int { 20 }

    @Published private(set) var nowPlaying = NowPlayingSnapshot.idle
    @Published private(set) var artwork: NSImage?
    @Published private(set) var outputDevices: [AudioOutputDevice] = []

    private let probe: NowPlayingProbe
    private let audioCatalog: AudioOutputCatalog
    private var pollTimer: RepeatingTimer?
    private let pollInterval: TimeInterval
    private(set) var currentPollInterval: TimeInterval
    private let workQueue = DispatchQueue(label: "se.golife.morganizer.media.work", qos: .utility)
    private let refreshLock = NSLock()
    private var refreshInFlight = false
    private var previousProbe = NowPlayingSnapshot.idle // Accessed only on workQueue.
    private let artworkLoader = ArtworkLoader()
    private var artworkTask: Task<Void, Never>?
    private var stopped = false
    private var workspaceObservers: [NSObjectProtocol] = []

    static let pausedPollFactor: TimeInterval = 2
    static let idlePollFactor: TimeInterval = 4

    public init(
        probe: NowPlayingProbe = NowPlayingProbe(),
        audioCatalog: AudioOutputCatalog = AudioOutputCatalog(),
        pollInterval: TimeInterval = 2.0
    ) {
        self.probe = probe
        self.audioCatalog = audioCatalog
        self.pollInterval = pollInterval
        self.currentPollInterval = pollInterval
    }

    public func start() {
        guard pollTimer == nil else { return }
        stopped = false
        observeWorkspace()
        schedulePollTimer(interval: pollInterval)
        refresh()
    }

    public func stop() {
        pollTimer?.invalidate()
        pollTimer = nil
        removeWorkspaceObservers()
        stopped = true
        artworkTask?.cancel()
        artworkTask = nil
        artwork = nil
    }

    static func pollInterval(for snapshot: NowPlayingSnapshot, base: TimeInterval) -> TimeInterval {
        if snapshot.isPlaying { return base }
        if snapshot.isIdle { return base * idlePollFactor }
        return base * pausedPollFactor
    }

    private func schedulePollTimer(interval: TimeInterval) {
        pollTimer?.invalidate()
        currentPollInterval = interval
        pollTimer = RepeatingTimer.schedule(interval: interval) { [weak self] in
            self?.refresh()
        }
    }

    private func observeWorkspace() {
        guard workspaceObservers.isEmpty else { return }
        let center = NSWorkspace.shared.notificationCenter
        let refreshOnChange: (Notification) -> Void = { [weak self] _ in
            self?.refresh()
        }
        workspaceObservers = [
            center.addObserver(
                forName: NSWorkspace.didLaunchApplicationNotification,
                object: nil,
                queue: .main,
                using: refreshOnChange
            ),
            center.addObserver(
                forName: NSWorkspace.didTerminateApplicationNotification,
                object: nil,
                queue: .main,
                using: refreshOnChange
            )
        ]
    }

    private func removeWorkspaceObservers() {
        let center = NSWorkspace.shared.notificationCenter
        for observer in workspaceObservers {
            center.removeObserver(observer)
        }
        workspaceObservers = []
    }

    public func compactContent() -> some View {
        MediaCompactView(module: self)
    }

    public func compactLiveLeading() -> some View {
        MediaCompactLiveLeading(module: self)
    }

    public func compactLiveTrailing() -> some View {
        MediaCompactLiveTrailing(module: self)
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
            let snapshot = self.probe.currentSnapshot(reusing: self.previousProbe)
            self.previousProbe = snapshot
            let devices = self.audioCatalog.listDevices()
            DispatchQueue.main.async {
                if !self.stopped {
                    self.updatePlayback(snapshot)
                    if self.outputDevices != devices {
                        self.outputDevices = devices
                    }
                    self.updatePollCadence(for: snapshot)
                }
                self.refreshLock.lock()
                self.refreshInFlight = false
                self.refreshLock.unlock()
            }
        }
    }

    private func updatePollCadence(for snapshot: NowPlayingSnapshot) {
        guard pollTimer != nil else { return }
        let next = Self.pollInterval(for: snapshot, base: pollInterval)
        guard next != currentPollInterval else { return }
        schedulePollTimer(interval: next)
    }

    @MainActor
    func updatePlayback(_ snapshot: NowPlayingSnapshot) {
        let previous = nowPlaying
        if previous != snapshot { nowPlaying = snapshot }
        if artworkTask != nil, !snapshot.isIdle, previous.artworkURL == snapshot.artworkURL,
           previous.artworkData == snapshot.artworkData { return }
        artworkTask?.cancel()
        artworkTask = nil
        if artwork != nil { artwork = nil }
        guard !snapshot.isIdle, snapshot.artworkURL != nil || snapshot.artworkData != nil else { return }
        artworkTask = Task { [weak self, artworkLoader] in
            guard let image = await artworkLoader.image(for: snapshot), !Task.isCancelled else { return }
            self?.artwork = NSImage(cgImage: image, size: .zero)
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