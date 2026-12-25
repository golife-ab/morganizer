import SwiftUI
import XCTest
@testable import MorganizerLib

private final class MockScriptRunner: AppleScriptRunning, @unchecked Sendable {
    var responses: [String: String] = [:]
    private(set) var scriptsRun: [String] = []

    init(responses: [String: String] = [:]) {
        self.responses = responses
    }

    func run(source: String) -> String? {
        scriptsRun.append(source)
        for (key, value) in responses {
            if source.contains(key) {
                return value
            }
        }
        return "idle"
    }
}

private final class MockPlaybackAppRunning: PlaybackAppRunning, @unchecked Sendable {
    var runningClients: Set<PlaybackClient> = []
    let streamingID = "se.golife.client"

    func runningIdentifier(for client: PlaybackClient) -> String? {
        guard isRunning(client: client) else { return nil }
        return client == .streaming ? streamingID : client.bundleIdentifier
    }

    func isRunning(client: PlaybackClient) -> Bool {
        runningClients.contains(client)
    }
}

final class NowPlayingProbeTests: XCTestCase {
    func testStreamingRequiresPlaybackVocabularyAndValidIdentifier() {
        let dictionary = """
        <property name="current track"/><property name="player state"/>
        <command name="next track"/><command name="previous track"/>
        """
        XCTAssertTrue(SystemPlaybackAppRunning.supportsPlayback(id: "se.golife.client", dictionary: dictionary))
        XCTAssertFalse(SystemPlaybackAppRunning.supportsPlayback(id: "se.golife.client", dictionary: ""))
        XCTAssertFalse(SystemPlaybackAppRunning.supportsPlayback(id: "invalid\".client", dictionary: dictionary))
    }

    func testParseProbeResultPlaying() {
        let probe = NowPlayingProbe(runner: MockScriptRunner())
        let snapshot = probe.parseProbeResult("Track\tArtist\tAlbum\tplaying", client: .music)
        XCTAssertEqual(snapshot?.title, "Track")
        XCTAssertEqual(snapshot?.artist, "Artist")
        XCTAssertTrue(snapshot?.isPlaying == true)
        XCTAssertEqual(snapshot?.client, .music)
    }

    func testParseProbeResultPaused() {
        let probe = NowPlayingProbe(runner: MockScriptRunner())
        let snapshot = probe.parseProbeResult("Song\tSinger\tLP\tpaused", client: .streaming)
        XCTAssertEqual(snapshot?.isPlaying, false)
        XCTAssertEqual(snapshot?.client, .streaming)
    }

    func testPrefersPlayingClient() {
        let apps = MockPlaybackAppRunning()
        apps.runningClients = [.music, .streaming]
        let runner = MockScriptRunner(responses: [
            "Music": "Alpha\tA\tAL\tpaused",
            apps.streamingID: "Beta\tB\tBL\tplaying"
        ])
        let probe = NowPlayingProbe(runner: runner, appRunning: apps)
        let snapshot = probe.currentSnapshot()
        XCTAssertEqual(snapshot.title, "Beta")
        XCTAssertTrue(snapshot.isPlaying)
        XCTAssertEqual(snapshot.client, .streaming)
        probe.nextTrack(snapshot: snapshot)
        XCTAssertTrue(runner.scriptsRun.last?.contains("tell application id \"\(apps.streamingID)\"") == true)
        XCTAssertTrue(runner.scriptsRun.last?.contains("next track") == true)
    }

    func testIdleWhenNoPlayers() {
        let probe = NowPlayingProbe(runner: MockScriptRunner(), appRunning: MockPlaybackAppRunning())
        XCTAssertTrue(probe.currentSnapshot().isIdle)
    }

    func testProbeSkippedWhenAppNotRunning() {
        let runner = MockScriptRunner(responses: [
            "Music": "Ghost\tG\tAL\tplaying"
        ])
        let probe = NowPlayingProbe(runner: runner, appRunning: MockPlaybackAppRunning())
        XCTAssertTrue(probe.currentSnapshot().isIdle)
        XCTAssertTrue(runner.scriptsRun.isEmpty)
    }

    func testTransportSendsPlayCommandWhenRunning() {
        let apps = MockPlaybackAppRunning()
        apps.runningClients = [.music]
        let runner = MockScriptRunner()
        let probe = NowPlayingProbe(runner: runner, appRunning: apps)
        let paused = NowPlayingSnapshot(title: "T", artist: "A", album: "", isPlaying: false, client: .music)
        probe.togglePlayPause(snapshot: paused)
        XCTAssertTrue(runner.scriptsRun.contains { $0.contains("play") && $0.contains("Music") })
    }

    func testTransportSkippedWhenAppNotRunning() {
        let runner = MockScriptRunner()
        let probe = NowPlayingProbe(runner: runner, appRunning: MockPlaybackAppRunning())
        let paused = NowPlayingSnapshot(title: "T", artist: "A", album: "", isPlaying: false, client: .music)
        probe.togglePlayPause(snapshot: paused)
        XCTAssertTrue(runner.scriptsRun.isEmpty)
    }

    func testAppleScriptDoesNotUseRunningKeyword() {
        let apps = MockPlaybackAppRunning()
        apps.runningClients = [.music]
        let runner = MockScriptRunner(responses: ["Music": "T\tA\tL\tplaying"])
        let probe = NowPlayingProbe(runner: runner, appRunning: apps)
        _ = probe.currentSnapshot()
        XCTAssertFalse(runner.scriptsRun.contains { $0.contains("set running") })
        XCTAssertFalse(runner.scriptsRun.contains { $0.contains("System Events") })
    }
}

final class MediaModuleTests: XCTestCase {
    func testStartStopLifecycle() {
        let module = MediaModule(pollInterval: 10_000)
        module.start()
        module.start()
        module.stop()
        module.stop()
        XCTAssertTrue(module.isEnabled)
    }

    func testRefreshUpdatesPublishedState() {
        let apps = MockPlaybackAppRunning()
        apps.runningClients = [.music]
        let runner = MockScriptRunner(responses: [
            "Music": "Live\tBand\tSet\tplaying"
        ])
        let module = MediaModule(
            probe: NowPlayingProbe(runner: runner, appRunning: apps),
            pollInterval: 10_000
        )
        let done = expectation(description: "refresh published")
        module.refresh()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            XCTAssertEqual(module.nowPlaying.title, "Live")
            XCTAssertTrue(module.nowPlaying.isPlaying)
            done.fulfill()
        }
        wait(for: [done], timeout: 2)
    }

    func testConformsToModuleContract() {
        let module = MediaModule()
        XCTAssertEqual(module.id, "media")
        XCTAssertEqual(module.title, "Media")
        _ = module.compactContent()
        _ = module.expandedContent()
        _ = module.settingsContent()
    }

    func testLiveCompactActivityOnlyWhilePlaying() {
        let apps = MockPlaybackAppRunning()
        apps.runningClients = [.music]
        let runner = MockScriptRunner(responses: [
            "Music": "Live\tBand\tSet\tplaying"
        ])
        let module = MediaModule(
            probe: NowPlayingProbe(runner: runner, appRunning: apps),
            pollInterval: 10_000
        )
        XCTAssertFalse(module.showsCompactLiveActivity)
        let done = expectation(description: "playing published")
        module.refresh()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            XCTAssertTrue(module.nowPlaying.isPlaying)
            XCTAssertTrue(module.showsCompactLiveActivity)
            done.fulfill()
        }
        wait(for: [done], timeout: 2)
    }
}

final class PlaybackClientTests: XCTestCase {
    func testBundleIdentifiers() {
        XCTAssertEqual(PlaybackClient.music.bundleIdentifier, "com.apple.Music")
        XCTAssertNotEqual(PlaybackClient.streaming.bundleIdentifier, PlaybackClient.music.bundleIdentifier)
    }
}

final class AudioOutputCatalogTests: XCTestCase {
    func testListDevicesDoesNotCrash() {
        let devices = AudioOutputCatalog().listDevices()
        XCTAssertFalse(devices.isEmpty)
    }

    func testDefaultDeviceAppearsInList() throws {
        let catalog = AudioOutputCatalog()
        guard let defaultID = catalog.defaultOutputDeviceID() else {
            throw XCTSkip("No default output device on this host")
        }
        let devices = catalog.listDevices()
        XCTAssertTrue(devices.contains { $0.id == defaultID && $0.isDefault })
    }
}