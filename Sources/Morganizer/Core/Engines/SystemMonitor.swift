import AppKit
import SwiftUI
import CoreAudio
import IOKit.ps


// MARK: - System monitor (volume, brightness, battery)

@MainActor
enum BatteryEventRouter { static var monitor: SystemMonitor? }

@MainActor
final class SystemMonitor {
    static let shared = SystemMonitor()
    private var brightnessTimer: Timer?
    private var runLoopSource: CFRunLoopSource?
    private let volumeWatcher = VolumeWatcher()
    private var lastVolume: Float = -1
    private var lastBrightness: Float = -1
    private var lastAudibleVolume: Float = 0.5
    private var suppressVolumeHUDUntil = Date.distantPast
    private var startedAt = Date()
    private var lastBrightnessKey = Date.distantPast
    private var keyMonitors: [Any] = []

    func start() {
        startedAt = Date()
        readBattery()
        BatteryEventRouter.monitor = self
        let callback: @convention(c) (UnsafeMutableRawPointer?) -> Void = { _ in
            Task { @MainActor in BatteryEventRouter.monitor?.batteryChanged() }
        }
        if let src = IOPSNotificationCreateRunLoopSource(callback, nil) {
            runLoopSource = src.takeRetainedValue()
            CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .defaultMode)
        }
        volumeWatcher.start { Task { @MainActor in SystemMonitor.shared.refreshAudio() } }
        if let b = MediaEngine.shared.brightness() { SystemModel.shared.brightness = b; lastBrightness = b }
        // Brightness keys arrive as "system defined" events (NX_KEYTYPE_BRIGHTNESS_UP = 2,
        // DOWN = 3). Remember when one was pressed so only deliberate changes show the HUD.
        let handler: (NSEvent) -> Void = { e in
            guard e.subtype.rawValue == 8 else { return }
            let code = (e.data1 & 0xFFFF0000) >> 16
            guard code == 2 || code == 3 else { return }
            MainActor.assumeIsolated { SystemMonitor.shared.brightnessKeyPressed() }
        }
        if let m = NSEvent.addGlobalMonitorForEvents(matching: .systemDefined, handler: handler) { keyMonitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: .systemDefined, handler: { e in handler(e); return e }) { keyMonitors.append(m) }
        // There is no brightness notification on macOS; the keys trigger
        // their own reads, so this slow one only keeps the number fresh. It writes only when the value changes.
        let t = Timer(timeInterval: 2, repeats: true) { _ in Task { @MainActor in SystemMonitor.shared.brightnessTick() } }
        t.tolerance = 0.1
        RunLoop.main.add(t, forMode: .common)
        brightnessTimer = t
    }

    private var settled: Bool { Date().timeIntervalSince(startedAt) > 3 }

    fileprivate func batteryChanged() {
        let model = SystemModel.shared
        let wasPlugged = model.plugged
        readBattery()
        if settled, wasPlugged != model.plugged {
            let plugged = model.plugged
            LivingLight.shared.powerChanged(plugged: plugged) {
                // Skip it if the charger has already moved again.
                guard P.hudBattery, model.plugged == plugged else { return }
                IslandModel.shared.showHUD(.battery, value: Double(model.batteryLevel) / 100, charging: plugged, seconds: 2.4)
            }
        }
    }

    private func readBattery() {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef] else { return }
        let model = SystemModel.shared
        for ps in list {
            guard let desc = IOPSGetPowerSourceDescription(snapshot, ps)?.takeUnretainedValue() as? [String: Any] else { continue }
            let cap = desc[kIOPSCurrentCapacityKey as String] as? Int ?? 100
            let max = desc[kIOPSMaxCapacityKey as String] as? Int ?? 100
            let level = max > 0 ? Int(Double(cap) / Double(max) * 100) : 100
            let plugged = (desc[kIOPSPowerSourceStateKey as String] as? String) == "AC Power"
            let charging = desc[kIOPSIsChargingKey as String] as? Bool ?? false
            if !model.hasBattery { model.hasBattery = true }
            if model.batteryLevel != level { model.batteryLevel = level }
            if model.plugged != plugged { model.plugged = plugged }
            if model.charging != charging { model.charging = charging }
            break
        }
    }

    func refreshAudio() {
        let defaultDevice = Audio.defaultOutputDevice()
        let value = Audio.snapshot(defaultDevice)
        let model = SystemModel.shared
        let deviceChanged = model.deviceName != value.name
        if let defaultDevice, model.deviceID != defaultDevice { model.deviceID = defaultDevice }
        if deviceChanged || model.outputs.isEmpty {
            let outputs = Audio.outputDevices()
            if model.outputs != outputs { model.outputs = outputs }
        }
        let muteChanged = model.muted != value.muted
        if deviceChanged { model.deviceName = value.name }
        if model.volumeSupported != value.supported { model.volumeSupported = value.supported }
        if model.muted != value.muted { model.muted = value.muted }
        if model.muteSupported != value.muteSupported { model.muteSupported = value.muteSupported }
        if value.volume > 0.001 { lastAudibleVolume = value.volume }
        let effective = value.effectiveVolume
        if model.volume != effective { model.volume = effective }
        let changed = lastVolume >= 0 && (abs(effective - lastVolume) > 0.004 || muteChanged) && !deviceChanged
        if changed, settled, P.hudVolume, Date() > suppressVolumeHUDUntil {
            IslandModel.shared.showHUD(.volume, value: Double(effective))
        }
        lastVolume = effective
    }

    fileprivate func brightnessKeyPressed() {
        lastBrightnessKey = Date()
        // The level changes a moment after the key; read it a few times so the bar follows.
        for delay in [0.02, 0.08, 0.2, 0.4] { DispatchQueue.main.asyncAfter(deadline: .now() + delay) { SystemMonitor.shared.brightnessTick() } }
    }

    func brightnessTick() {
        guard let b = MediaEngine.shared.brightness() else { return }
        guard abs(b - lastBrightness) > 0.0005 else { return }
        SystemModel.shared.brightness = b
        // Only show the HUD right after you press a brightness key — never for True
        // Tone or auto-brightness adjusting the screen on its own (macOS doesn't either).
        if lastBrightness >= 0, settled, P.hudBrightness, Date().timeIntervalSince(lastBrightnessKey) < 1.5 {
            IslandModel.shared.showHUD(.brightness, value: Double(b))
        }
        lastBrightness = b
    }

    func toggleMute() {
        guard let device = Audio.defaultOutputDevice() else { return }
        suppressVolumeHUDUntil = Date().addingTimeInterval(1)
        let s = Audio.snapshot(device)
        if s.muted || s.effectiveVolume < 0.001 {
            _ = Audio.setVolume(s.volume > 0.001 ? s.volume : lastAudibleVolume, on: device)
            _ = Audio.setMuted(false, on: device)
        } else if !Audio.setMuted(true, on: device) {
            _ = Audio.setVolume(0, on: device)
        }
        refreshAudio()
    }

    func setVolume(_ v: Float) {
        guard let device = Audio.defaultOutputDevice() else { return }
        suppressVolumeHUDUntil = Date().addingTimeInterval(1)
        let ok = Audio.setVolume(v, on: device)
        if ok && v > 0 { _ = Audio.setMuted(false, on: device) }
        SystemModel.shared.audioError = ok ? nil : "This output doesn't allow volume changes."
        refreshAudio()
    }
}

