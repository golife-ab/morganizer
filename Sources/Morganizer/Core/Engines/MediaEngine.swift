import AppKit
import SwiftUI
import CoreAudio
import IOKit.ps


// MARK: - Media engine

// Streams now-playing data through the bundled mediaremote-adapter helper
// (BSD-3-Clause, github.com/ungive/mediaremote-adapter). The helper runs under
// /usr/bin/perl, which mediaremoted trusts on macOS 15.4 and later.
final class MediaEngine: @unchecked Sendable {
    static let shared = MediaEngine()

    private typealias GetBrightnessFn = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
    private var displayHandle: UnsafeMutableRawPointer?
    private var process: Process?
    private var stopping = false
    private var restartDelay: Double = 2
    private var seekWork: DispatchWorkItem?
    private var scriptPath: String?
    private var fwPath: String?
    private let queue = DispatchQueue(label: "morganizer.media", qos: .userInitiated)
    private var buffer = Data()
    private var payload: [String: Any] = [:]
    private var lastArtworkHash = 0
    private var lastLook = ""
    private var artIsIcon = false
    private var cachedArtwork: NSImage?
    private var cachedAccent: NSColor?
    private var iconCache: [String: (String, NSImage?)] = [:]

    func start() {
        displayHandle = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY)
        let dir = ProcessInfo.processInfo.environment["MORGANIZER_ADAPTER_DIR"] ?? Bundle.main.resourceURL?.path
        if let dir {
            let script = dir + "/mediaremote-adapter.pl", fw = dir + "/MediaRemoteAdapter.framework"
            if FileManager.default.fileExists(atPath: script) && FileManager.default.fileExists(atPath: fw) { scriptPath = script; fwPath = fw }
        }
        guard scriptPath != nil else {
            Task { @MainActor in MediaModel.shared.error = "The media helper is missing. Reinstall Morganizer." }
            return
        }
        queue.async { self.clearAbandonedHelpers(); self.startStream(); self.refresh() }
    }

    /// A crash or force quit leaves the last helper running with nobody listening.
    /// Ends only this copy of Morganizer's own, and only ones whose app is gone (parent 1).
    private func clearAbandonedHelpers() {
        guard let scriptPath else { return }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/pkill")
        p.arguments = ["-P", "1", "-f", NSRegularExpression.escapedPattern(for: scriptPath)]
        p.standardError = FileHandle.nullDevice
        do { try p.run(); p.waitUntilExit() } catch {}
    }

    private func startStream() {
        guard let scriptPath, let fwPath else { return }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        p.arguments = [scriptPath, fwPath, "stream", "--micros"]
        let out = Pipe()
        p.standardOutput = out
        p.standardError = FileHandle.nullDevice
        p.terminationHandler = { [weak self] _ in
            guard let self else { return }
            self.queue.async {
                guard !self.stopping else { return }
                self.process = nil; self.buffer.removeAll()
                let delay = self.restartDelay
                self.restartDelay = min(30, delay * 2)
                self.queue.asyncAfter(deadline: .now() + delay) {
                    guard !self.stopping, self.process == nil else { return }
                    self.startStream(); self.refresh()
                }
            }
        }
        out.fileHandleForReading.readabilityHandler = { [weak self] fh in
            let data = fh.availableData
            guard !data.isEmpty else { fh.readabilityHandler = nil; return }
            self?.queue.async { self?.ingest(data) }
        }
        do { try p.run(); process = p }
        catch { Task { @MainActor in MediaModel.shared.error = "Media connection unavailable." } }
    }

    private func ingest(_ data: Data) {
        buffer.append(data)
        while let idx = buffer.firstIndex(of: 0x0A) {
            let line = buffer.subdata(in: buffer.startIndex..<idx)
            buffer.removeSubrange(buffer.startIndex...idx)
            guard !line.isEmpty,
                  let obj = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
                  obj["type"] as? String == "data",
                  let update = obj["payload"] as? [String: Any] else { continue }
            var merged: [String: Any] = (obj["diff"] as? Bool ?? false) ? payload : [:]
            for (k, v) in update { if v is NSNull { merged.removeValue(forKey: k) } else { merged[k] = v } }
            payload = merged
            restartDelay = 2
            // Some updates (a pause, a resume) arrive without a position. Only
            // trust the stored elapsed/timestamp when this update carried one.
            apply(merged, timing: update["elapsedTimeMicros"] is NSNumber || update["timestampEpochMicros"] is NSNumber)
        }
    }

    private func appInfo(_ bundleID: String) -> (String, NSImage?) {
        if let cached = iconCache[bundleID] { return cached }
        var info: (String, NSImage?) = ("Media", nil)
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            let name = FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
            let icon = NSWorkspace.shared.icon(forFile: url.path)
            icon.size = NSSize(width: 64, height: 64)
            info = (name, icon)
        }
        iconCache[bundleID] = info
        return info
    }

    private func apply(_ d: [String: Any], timing updateHasTiming: Bool = true) {
        // While paused the system often reports no position at all; treat that as
        // "unknown" and hold the current position rather than snapping to 0:00.
        let timing = updateHasTiming && d["elapsedTimeMicros"] is NSNumber
        let title = d["title"] as? String ?? ""
        let artist = d["artist"] as? String ?? ""
        let album = d["album"] as? String ?? ""
        let playing = d["playing"] as? Bool ?? false
        let bundleID = (d["parentApplicationBundleIdentifier"] as? String) ?? (d["bundleIdentifier"] as? String) ?? ""
        let active = !title.isEmpty || !bundleID.isEmpty
        let duration = ((d["durationMicros"] as? NSNumber)?.doubleValue ?? 0) / 1_000_000
        let elapsed = ((d["elapsedTimeMicros"] as? NSNumber)?.doubleValue ?? 0) / 1_000_000
        let stampMicros = (d["timestampEpochMicros"] as? NSNumber)?.doubleValue ?? 0
        let stamp = stampMicros > 0 ? Date(timeIntervalSince1970: stampMicros / 1_000_000) : Date()
        let rateValue = (d["playbackRate"] as? NSNumber)?.doubleValue ?? 1
        let rate = playing ? (rateValue > 0 ? rateValue : 1) : 0
        let canSkip = !(d["prohibitsSkip"] as? Bool ?? false)
        let skip15 = (d["supportsFastForward15Seconds"] as? Bool ?? false) && (d["supportsRewind15Seconds"] as? Bool ?? false)

        if let b64 = d["artworkData"] as? String, !b64.isEmpty {
            let hash = b64.hashValue
            if hash != lastArtworkHash, let data = Data(base64Encoded: b64), let image = NSImage.shrunk(data) ?? NSImage(data: data) {
                lastArtworkHash = hash; cachedArtwork = image; cachedAccent = image.islandAccent()
            }
        } else if d["artworkData"] == nil && !active {
            lastArtworkHash = 0; cachedArtwork = nil; cachedAccent = nil
        }
        let artwork = cachedArtwork, accent = cachedAccent
        let (appName, appIcon) = bundleID.isEmpty ? ("Media", nil) : appInfo(bundleID)
        let look = "\(lastArtworkHash)|\(bundleID)"
        if look != lastLook { lastLook = look; artIsIcon = cachedArtwork.map { art in appIcon.map(art.looksLike) ?? false } ?? false }
        let isIcon = artIsIcon
        let key = bundleID + "|" + title + "|" + artist

        Task { @MainActor in
            let m = MediaModel.shared
            let newTrack = key != m.trackKey && !title.isEmpty
            if m.error != nil { m.error = nil }
            if m.bundleID != bundleID { SecondPlayer.shared.handOver(from: m, to: bundleID) }
            if m.active != active { m.active = active }
            if m.title != title { m.title = title }
            if m.artist != artist { m.artist = artist }
            if m.album != album { m.album = album }
            if m.bundleID != bundleID { m.bundleID = bundleID; m.appName = appName; m.appIcon = appIcon }
            if m.artwork !== artwork { m.artwork = artwork }
            if m.artworkIsIcon != isIcon { m.artworkIsIcon = isIcon }
            if let accent, accent != m.accentNS { m.accentNS = accent; m.accent = Color(nsColor: accent) }
            if m.canSkip != canSkip { m.canSkip = canSkip }
            if m.supportsSkip15 != skip15 { m.supportsSkip15 = skip15 }
            if m.duration != duration { m.duration = duration }
            if timing || (newTrack && d["elapsedTimeMicros"] is NSNumber) {
                m.elapsedBase = elapsed; m.stamp = stamp
            } else if newTrack {
                m.elapsedBase = 0; m.stamp = Date()
            } else if m.rate != rate {
                // Play/pause without a new position: continue from where we are now.
                let now = Date()
                m.elapsedBase = m.elapsed(at: now); m.stamp = now
            }
            if m.rate != rate { m.rate = rate }
            if m.playing != playing { withAnimation(Motion.pick(Motion.morph)) { m.playing = playing } }
            if newTrack {
                let first = m.trackKey.isEmpty
                m.trackKey = key
                if playing && !first && P.trackPeek { IslandModel.shared.showPeek(.track) }
            }
            LockCards.shared.reconcile()
        }
    }

    func refresh() {
        guard let scriptPath, let fwPath else { return }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        p.arguments = [scriptPath, fwPath, "get", "--micros"]
        let out = Pipe()
        p.standardOutput = out; p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return }
        DispatchQueue.global().asyncAfter(deadline: .now() + 5) { if p.isRunning { p.terminate() } }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        let text = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if text == "null" || text.isEmpty { payload = [:]; apply([:]) }
        else if let d = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any] { payload = d; apply(d) }
    }

    private var lastResync = Date.distantPast
    /// Asks the system for the exact position again. Called when the island
    /// opens, when the Mac locks, and every 15 s while a timeline is visible,
    /// so the scrubber can never drift from Spotify or Music.
    func resync() {
        queue.async {
            guard Date().timeIntervalSince(self.lastResync) > 2 else { return }
            self.lastResync = Date()
            self.refresh()
        }
    }

    func retry() { queue.async { if self.process == nil && !self.stopping { self.startStream() }; self.refresh() } }

    func stop() {
        queue.sync { stopping = true; process?.terminationHandler = nil; process?.terminate(); process = nil }
    }

    private func run(_ args: [String]) {
        guard let scriptPath, let fwPath else { return }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        p.arguments = [scriptPath, fwPath] + args
        p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
        try? p.run()
    }

    func send(_ id: Int) { queue.async { self.run(["send", String(id)]) } }
    func toggle() { send(2) }
    func next() { send(4) }
    func previous() { send(5) }

    func seek(to seconds: Double) {
        guard seconds.isFinite, seconds >= 0 else { return }
        queue.async {
            self.seekWork?.cancel()
            let work = DispatchWorkItem { self.run(["seek", String(Int(seconds * 1_000_000))]) }
            self.seekWork = work
            self.queue.asyncAfter(deadline: .now() + 0.08, execute: work)
        }
    }

    // Brightness (DisplayServices, private). Read only; Morganizer never sets it.
    func brightness() -> Float? {
        guard let dh = displayHandle, let sym = dlsym(dh, "DisplayServicesGetBrightness") else { return nil }
        let fn = unsafeBitCast(sym, to: GetBrightnessFn.self)
        var v: Float = 0
        guard let id = NSScreen.screens.compactMap({ ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value }).first(where: { CGDisplayIsBuiltin($0) != 0 }) else { return nil }
        return fn(id, &v) == 0 ? v : nil
    }
}

