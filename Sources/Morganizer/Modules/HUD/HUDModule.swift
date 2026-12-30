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

    public static let defaultFallbackPollInterval: TimeInterval = 20

    @Published private(set) var volume = HUDVolumeSnapshot.unavailable
    @Published private(set) var brightness = HUDBrightnessSnapshot.unavailable
    @Published private(set) var overlayActive = false

    private let volumeController: VolumeControlling
    private let brightnessController: BrightnessControlling
    private let volumeMonitor: VolumeChangeMonitoring?
    private let displayListMonitor: DisplayListChangeMonitoring?
    private let lifecycle: LifecycleObserver
    private var pollTimer: RepeatingTimer?
    private let pollInterval: TimeInterval
    private let workQueue = DispatchQueue(label: "se.golife.morganizer.hud.work", qos: .utility)
    private let refreshLock = NSLock()
    private var refreshInFlight = false
    private var isRunning = true
    private var lastVolume: HUDVolumeSnapshot?
    private var overlayHideWork: DispatchWorkItem?
    private let overlayDuration: TimeInterval = 1.8

    public init(
        volumeController: VolumeControlling = SystemVolumeController(),
        brightnessController: BrightnessControlling = DisplayBrightnessController(),
        pollInterval: TimeInterval = HUDModule.defaultFallbackPollInterval
    ) {
        self.volumeController = volumeController
        self.brightnessController = brightnessController
        self.pollInterval = pollInterval
        self.lifecycle = .shared
        self.volumeMonitor = volumeController is SystemVolumeController ? SystemVolumeChangeMonitor() : nil
        self.displayListMonitor = brightnessController is DisplayBrightnessController
            ? ScreenParametersDisplayMonitor()
            : nil
    }

    init(
        volumeController: VolumeControlling,
        brightnessController: BrightnessControlling,
        pollInterval: TimeInterval,
        volumeMonitor: VolumeChangeMonitoring?,
        displayListMonitor: DisplayListChangeMonitoring?,
        lifecycle: LifecycleObserver = .shared
    ) {
        self.volumeController = volumeController
        self.brightnessController = brightnessController
        self.pollInterval = pollInterval
        self.volumeMonitor = volumeMonitor
        self.displayListMonitor = displayListMonitor
        self.lifecycle = lifecycle
    }

    public func start() {
        guard pollTimer == nil else { return }
        isRunning = true
        refresh()
        volumeMonitor?.start { [weak self] in
            self?.refresh()
        }
        displayListMonitor?.start { [weak self] in
            self?.brightnessController.invalidateDisplayCache()
            self?.refresh()
        }
        pollTimer = RepeatingTimer.schedule(interval: pollInterval, lifecycle: lifecycle) { [weak self] in
            self?.refresh()
        }
    }

    public func stop() {
        isRunning = false
        pollTimer?.invalidate()
        pollTimer = nil
        volumeMonitor?.stop()
        displayListMonitor?.stop()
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
        if isRunning && brightness.canControl && scalar != brightness.scalar {
            pulseOverlay()
        }
        workQueue.async { [weak self] in
            guard let self else { return }
            self.brightnessController.setBrightnessScalar(scalar)
            self.refresh()
        }
    }

    private func publishSnapshots(volume: HUDVolumeSnapshot, brightness: HUDBrightnessSnapshot) {
        let volumeChanged = lastVolume.map { $0 != volume } ?? false
        if self.volume != volume {
            self.volume = volume
        }
        if self.brightness != brightness {
            self.brightness = brightness
        }
        lastVolume = volume
        // Polling cannot distinguish ambient light adjustments from external controls.
        if volumeChanged {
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
