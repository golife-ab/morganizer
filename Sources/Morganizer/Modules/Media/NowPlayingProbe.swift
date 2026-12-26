import AppKit
import Foundation

public protocol AppleScriptRunning: Sendable {
    func run(source: String) -> String?
    func artwork(source: String) -> (track: String, data: Data)?
}

public extension AppleScriptRunning {
    func artwork(source: String) -> (track: String, data: Data)? { nil }
}

/// Compiles each distinct AppleScript once and reuses it. `NSAppleScript` is not
/// thread-safe, so compile and execute stay under one lock for the media work queue.
public final class SystemAppleScriptRunner: AppleScriptRunning, @unchecked Sendable {
    private let lock = NSLock()
    private var compiledScripts: [String: NSAppleScript] = [:]
    private var failedSources: Set<String> = []
    private(set) var compileCount = 0

    public init() {}

    public func run(source: String) -> String? {
        execute(source)?.stringValue
    }

    public func artwork(source: String) -> (track: String, data: Data)? {
        guard let result = execute(source), result.numberOfItems == 2,
              let track = result.atIndex(1)?.stringValue,
              let data = result.atIndex(2)?.data, !data.isEmpty else { return nil }
        return (track, data)
    }

    private func execute(_ source: String) -> NSAppleEventDescriptor? {
        lock.lock()
        defer { lock.unlock() }
        guard let script = compiledScript(for: source) else { return nil }
        var error: NSDictionary?
        let output = script.executeAndReturnError(&error)
        if error != nil { return nil }
        return output
    }

    private func compiledScript(for source: String) -> NSAppleScript? {
        if let cached = compiledScripts[source] { return cached }
        if failedSources.contains(source) { return nil }
        compileCount += 1
        guard let script = NSAppleScript(source: source) else {
            failedSources.insert(source)
            return nil
        }
        var error: NSDictionary?
        guard script.compileAndReturnError(&error) else {
            failedSources.insert(source)
            return nil
        }
        compiledScripts[source] = script
        return script
    }
}

public struct NowPlayingProbe: Sendable {
    private let runner: AppleScriptRunning
    private let appRunning: PlaybackAppRunning

    public init(
        runner: AppleScriptRunning = SystemAppleScriptRunner(),
        appRunning: PlaybackAppRunning = SystemPlaybackAppRunning()
    ) {
        self.runner = runner
        self.appRunning = appRunning
    }

    public func currentSnapshot(reusing previous: NowPlayingSnapshot = .idle) -> NowPlayingSnapshot {
        var candidates: [NowPlayingSnapshot] = []
        for client in PlaybackClient.allCases {
            if let snapshot = probe(client: client), !snapshot.isIdle {
                candidates.append(snapshot)
            }
        }
        guard var snapshot = candidates.first(where: { $0.isPlaying }) ?? candidates.first else {
            return .idle
        }
        guard snapshot.client == .music else { return snapshot }
        if previous.client == .music, previous.title == snapshot.title,
           previous.artist == snapshot.artist, previous.album == snapshot.album {
            snapshot.artworkData = previous.artworkData
        } else if let id = appRunning.runningIdentifier(for: .music) {
            // Verify the track again in case playback advanced between Apple events.
            let source = """
            tell application id "\(id)"
                set trackKey to name of current track & tab & artist of current track & tab & album of current track
                return {trackKey, raw data of artwork 1 of current track}
            end tell
            """
            if let result = runner.artwork(source: source),
               result.track == [snapshot.title, snapshot.artist, snapshot.album].joined(separator: "\t") {
                snapshot.artworkData = result.data
            }
        }
        return snapshot
    }

    public func togglePlayPause(snapshot: NowPlayingSnapshot) {
        sendTransport(snapshot.client, command: snapshot.isPlaying ? "pause" : "play")
    }

    public func nextTrack(snapshot: NowPlayingSnapshot) {
        sendTransport(snapshot.client, command: "next track")
    }

    public func previousTrack(snapshot: NowPlayingSnapshot) {
        sendTransport(snapshot.client, command: "previous track")
    }

    private func probe(client: PlaybackClient) -> NowPlayingSnapshot? {
        guard let id = appRunning.runningIdentifier(for: client) else { return nil }
        let source = scriptBody(for: id, includeURL: client == .streaming)
        var result = runner.run(source: source)
        // Clients without the optional artwork vocabulary can fail at compile time.
        if result == nil, client == .streaming {
            result = runner.run(source: scriptBody(for: id, includeURL: false))
        }
        guard let raw = result?.trimmingCharacters(in: .newlines),
              !raw.isEmpty,
              raw != "idle" else {
            return nil
        }
        return parseProbeResult(raw, client: client)
    }

    private func sendTransport(_ client: PlaybackClient, command: String) {
        guard let id = appRunning.runningIdentifier(for: client) else { return }
        let source = """
        tell application id "\(id)"
            \(command)
        end tell
        """
        _ = runner.run(source: source)
    }

    private func scriptBody(for id: String, includeURL: Bool) -> String {
        let artwork = includeURL ? """
            try
                set coverURL to artwork url of current track
                if coverURL is not missing value then return trackInfo & tab & coverURL
            end try
        """ : ""
        return """
        tell application id "\(id)"
            try
                set trackName to name of current track
                set artistName to artist of current track
                set albumName to album of current track
                set stateText to player state as string
                set trackInfo to trackName & tab & artistName & tab & albumName & tab & stateText
                \(artwork)
                return trackInfo
            on error
                return "idle"
            end try
        end tell
        """
    }

    func parseProbeResult(_ raw: String, client: PlaybackClient) -> NowPlayingSnapshot? {
        let parts = raw.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
        guard parts.count >= 4 else { return nil }
        let state = parts[3].lowercased()
        let isPlaying = state == "playing"
        if state == "stopped" { return .idle }
        var artworkURL: URL?
        if client == .streaming, parts.count == 5,
           let url = URL(string: parts[4], encodingInvalidCharacters: false),
           url.scheme?.lowercased() == "https", url.host?.isEmpty == false {
            artworkURL = url
        }
        return NowPlayingSnapshot(
            title: parts[0],
            artist: parts[1],
            album: parts[2],
            isPlaying: isPlaying,
            client: client,
            artworkURL: artworkURL
        )
    }
}
