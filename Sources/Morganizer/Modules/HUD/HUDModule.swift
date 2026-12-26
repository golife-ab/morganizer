import Foundation
import SwiftUI

public final class HUDModule: MorganizerModule {
    public let id = "hud"
    public let title = "HUD"
    public let systemImage = "slider.horizontal.3"
    @Published public var isEnabled = true
    public var runsOutsideExpandedIsland: Bool { true }
    public var showsCompactLiveActivity: Bool { overlayActive }
    public var compactLiveActivityRank: Int { 40 }

    @Published private(set) var volume = HUDVolumeSnapshot.unavailable
    @Published private(set) var brightness = HUDBrightnessSnapshot.unavailable
    @Published private(set) var overlayActive = false

    private let volumeController: VolumeControlling
    private let brightnessController: BrightnessControlling
    private var pollTimer: Timer?
    private let pollInterval: TimeInterval
    private let workQueue = DispatchQueue(label: "se.golife.morganizer.hud.work", qos: .utility)
    private let refreshLock = NSLock()
    private var refreshInFlight = false
    private var isRunning = true
    private var lastVolume: HUDVolumeSnapshot?
    private var lastBrightness: HUDBrightnessSnapshot?
    private var overlayHideWork: DispatchWorkItem?
    private let overlayDuration: TimeInterval = 1.8

    public init(
        volumeController: VolumeControlling = SystemVolumeController(),
        brightnessController: BrightnessControlling = DisplayBrightnessController(),
        pollInterval: TimeInterval = 1.0
    ) {
        self.volumeController = volumeController
        self.brightnessController = brightnessController
        self.pollInterval = pollInterval
    }

    public func start() {
        guard pollTimer == nil else { return }
        isRunning = true
        refresh()
        let timer = Timer.scheduledTimer(withTimeInterval: pollInterval, repeats: true) { [weak self] _ in
            self?.refresh()
        }
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
    }

    public func stop() {
        isRunning = false
        pollTimer?.invalidate()
        pollTimer = nil
        overlayHideWork?.cancel()
        overlayHideWork = nil
        overlayActive = false
        refreshLock.lock()
        refreshInFlight = false
        refreshLock.unlock()
    }

    public func compactContent() -> some View {
        HUDCompactView(module: self)
    }

    public func compactLiveLeading() -> some View {
        HUDCompactLiveLeading(module: self)
    }

    public func compactLiveTrailing() -> some View {
        HUDCompactLiveTrailing(module: self)
    }

    public func expandedContent() -> some View {
        HUDExpandedView(module: self)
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
            let volumeSnapshot = self.volumeController.snapshot()
            let brightnessSnapshot = self.brightnessController.snapshot()
            DispatchQueue.main.async {
                defer {
                    self.refreshLock.lock()
                    self.refreshInFlight = false
                    self.refreshLock.unlock()
                }
                guard self.isRunning else { return }
                self.publishSnapshots(volume: volumeSnapshot, brightness: brightnessSnapshot)
            }
        }
    }

    func setVolumeScalar(_ scalar: Float) {
        workQueue.async { [weak self] in
            guard let self else { return }
            self.volumeController.setVolumeScalar(scalar)
            self.refresh()
        }
    }

    func setMuted(_ muted: Bool) {
        workQueue.async { [weak self] in
            guard let self else { return }
            self.volumeController.setMuted(muted)
            self.refresh()
        }
    }

    func toggleMute() {
        setMuted(!volume.isMuted)
    }

    func setBrightnessScalar(_ scalar: Float) {
        workQueue.async { [weak self] in
            guard let self else { return }
            self.brightnessController.setBrightnessScalar(scalar)
            self.refresh()
        }
    }

    private func publishSnapshots(volume: HUDVolumeSnapshot, brightness: HUDBrightnessSnapshot) {
        let volumeChanged = lastVolume.map { $0 != volume } ?? false
        let brightnessChanged = lastBrightness.map { $0 != brightness } ?? false
        if self.volume != volume {
            self.volume = volume
        }
        if self.brightness != brightness {
            self.brightness = brightness
        }
        lastVolume = volume
        lastBrightness = brightness
        if volumeChanged || brightnessChanged {
            pulseOverlay()
        }
    }

    private func pulseOverlay() {
        overlayActive = true
        overlayHideWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.overlayActive = false
        }
        overlayHideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + overlayDuration, execute: work)
    }
}