import AppKit
import Foundation

public protocol AppleScriptRunning: Sendable {
    func run(source: String) -> String?
}

public struct SystemAppleScriptRunner: AppleScriptRunning {
    public init() {}

    public func run(source: String) -> String? {
        var error: NSDictionary?
        guard let script = NSAppleScript(source: source) else { return nil }
        let output = script.executeAndReturnError(&error)
        if error != nil { return nil }
        return output.stringValue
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

    public func currentSnapshot() -> NowPlayingSnapshot {
        var candidates: [NowPlayingSnapshot] = []
        for client in PlaybackClient.allCases {
            if let snapshot = probe(client: client), !snapshot.isIdle {
                candidates.append(snapshot)
            }
        }
        if let playing = candidates.first(where: { $0.isPlaying }) {
            return playing
        }
        if let paused = candidates.first {
            return paused
        }
        return .idle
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
        guard appRunning.isRunning(client: client) else { return nil }
        let source = scriptBody(for: client)
        guard let raw = runner.run(source: source)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty,
              raw != "idle" else {
            return nil
        }
        return parseProbeResult(raw, client: client)
    }

    private func sendTransport(_ client: PlaybackClient, command: String) {
        guard appRunning.isRunning(client: client) else { return }
        let appName = applicationName(for: client)
        let source = """
        tell application "\(appName)"
            \(command)
        end tell
        """
        _ = runner.run(source: source)
    }

    private func applicationName(for client: PlaybackClient) -> String {
        switch client {
        case .music: return "Music"
        case .spotify: return "Spotify"
        }
    }

    private func scriptBody(for client: PlaybackClient) -> String {
        let appName = applicationName(for: client)
        return """
        tell application "\(appName)"
            try
                set trackName to name of current track
                set artistName to artist of current track
                set albumName to album of current track
                set stateText to player state as string
                return trackName & tab & artistName & tab & albumName & tab & stateText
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
        return NowPlayingSnapshot(
            title: parts[0],
            artist: parts[1],
            album: parts[2],
            isPlaying: isPlaying,
            client: client
        )
    }
}