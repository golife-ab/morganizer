import Combine
import CoreAudio
import CoreGraphics
import SwiftUI
import XCTest
@testable import MorganizerLib

private final class MockVolumeController: VolumeControlling, @unchecked Sendable {
    var snapshotValue = HUDVolumeSnapshot(scalar: 0.5, isMuted: false, canControl: true)
    private(set) var setVolumeCalls: [Float] = []
    private(set) var setMutedCalls: [Bool] = []

    func snapshot() -> HUDVolumeSnapshot {
        snapshotValue
    }

    func setVolumeScalar(_ scalar: Float) {
        setVolumeCalls.append(scalar)
        snapshotValue = HUDVolumeSnapshot(
            scalar: scalar,
            isMuted: snapshotValue.isMuted,
            canControl: snapshotValue.canControl
        )
    }

    func setMuted(_ muted: Bool) {
        setMutedCalls.append(muted)
        snapshotValue = HUDVolumeSnapshot(
            scalar: snapshotValue.scalar,
            isMuted: muted,
            canControl: snapshotValue.canControl
        )
    }
}

private final class DelayedVolumeController: VolumeControlling, @unchecked Sendable {
    var snapshotValue = HUDVolumeSnapshot(scalar: 0.99, isMuted: false, canControl: true)

    func snapshot() -> HUDVolumeSnapshot {
        Thread.sleep(forTimeInterval: 0.15)
        return snapshotValue
    }

    func setVolumeScalar(_ scalar: Float) {}
    func setMuted(_ muted: Bool) {}
}

private final class MockBrightnessController: BrightnessControlling, @unchecked Sendable {
    var snapshotValue = HUDBrightnessSnapshot(scalar: 0.75, canControl: true)
    private(set) var setBrightnessCalls: [Float] = []

    func snapshot() -> HUDBrightnessSnapshot {
        snapshotValue
    }

    func setBrightnessScalar(_ scalar: Float) {
        setBrightnessCalls.append(scalar)
        snapshotValue = HUDBrightnessSnapshot(scalar: scalar, canControl: true)
    }
}

final class HUDModuleTests: XCTestCase {
    func testStartStopLifecycle() {
        let module = HUDModule(pollInterval: 10_000)
        module.start()
        module.start()
        module.stop()
        module.stop()
        XCTAssertTrue(module.isEnabled)
    }

    func testRefreshUpdatesPublishedState() {
        let volume = MockVolumeController()
        volume.snapshotValue = HUDVolumeSnapshot(scalar: 0.42, isMuted: true, canControl: true)
        let brightness = MockBrightnessController()
        brightness.snapshotValue = HUDBrightnessSnapshot(scalar: 0.88, canControl: true)
        let module = HUDModule(
            volumeController: volume,
            brightnessController: brightness,
            pollInterval: 10_000
        )
        let done = expectation(description: "refresh published")
        module.refresh()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            XCTAssertEqual(module.volume.scalar, 0.42, accuracy: 0.001)
            XCTAssertTrue(module.volume.isMuted)
            XCTAssertEqual(module.brightness.scalar, 0.88, accuracy: 0.001)
            done.fulfill()
        }
        wait(for: [done], timeout: 2)
    }

    func testVolumeAndMuteMutationsUseController() {
        let volume = MockVolumeController()
        let brightness = MockBrightnessController()
        let module = HUDModule(
            volumeController: volume,
            brightnessController: brightness,
            pollInterval: 10_000
        )
        let done = expectation(description: "mutations")
        module.setVolumeScalar(0.25)
        module.setMuted(true)
        module.setBrightnessScalar(0.6)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            XCTAssertEqual(volume.setVolumeCalls, [0.25])
            XCTAssertEqual(volume.setMutedCalls, [true])
            XCTAssertEqual(brightness.setBrightnessCalls, [0.6])
            done.fulfill()
        }
        wait(for: [done], timeout: 2)
    }

    func testConformsToModuleContract() {
        let module = HUDModule()
        XCTAssertEqual(module.id, "hud")
        XCTAssertEqual(module.title, "HUD")
        _ = module.compactContent()
        _ = module.expandedContent()
    }

    func testExternalBrightnessUpdatesSilentlyButSliderShowsOverlay() {
        let brightness = MockBrightnessController()
        let module = HUDModule(volumeController: MockVolumeController(), brightnessController: brightness)
        defer { module.stop() }

        func refreshAndWait(for scalar: Float) {
            let updated = expectation(description: "brightness updated")
            let subscription = module.$brightness.first { $0.scalar == scalar }.sink { _ in
                DispatchQueue.main.async { updated.fulfill() }
            }
            module.refresh()
            wait(for: [updated], timeout: 2)
            subscription.cancel()
        }

        refreshAndWait(for: 0.75)
        brightness.snapshotValue = HUDBrightnessSnapshot(scalar: 0.2, canControl: true)
        refreshAndWait(for: 0.2)
        XCTAssertFalse(module.showsCompactLiveActivity)
        module.setBrightnessScalar(0.5)
        XCTAssertTrue(module.showsCompactLiveActivity)
    }

    func testOverlayActivatesAfterVolumeChange() {
        let volume = MockVolumeController()
        let brightness = MockBrightnessController()
        let module = HUDModule(
            volumeController: volume,
            brightnessController: brightness,
            pollInterval: 10_000
        )
        module.start()
        let primed = expectation(description: "initial snapshot")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            XCTAssertFalse(module.showsCompactLiveActivity)
            primed.fulfill()
        }
        wait(for: [primed], timeout: 2)

        volume.snapshotValue = HUDVolumeSnapshot(scalar: 0.2, isMuted: false, canControl: true)
        module.refresh()
        let changed = expectation(description: "overlay after change")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            XCTAssertTrue(module.showsCompactLiveActivity)
            changed.fulfill()
        }
        wait(for: [changed], timeout: 2)
        module.stop()
    }

    func testHUDVolumeSnapshotDisplayPercent() {
        let snap = HUDVolumeSnapshot(scalar: 0.456, isMuted: false, canControl: true)
        XCTAssertEqual(snap.displayPercent, 46)
        XCTAssertEqual(snap.effectivePercent, 46)
        let muted = HUDVolumeSnapshot(scalar: 0.9, isMuted: true, canControl: true)
        XCTAssertEqual(muted.effectivePercent, 0)
    }

    func testCompactOneLineSummaryFormat() {
        let volume = HUDVolumeSnapshot(scalar: 0.71, isMuted: false, canControl: true)
        let brightness = HUDBrightnessSnapshot(scalar: 0.4, canControl: true)
        XCTAssertEqual(HUDCompactFormatting.oneLineSummary(volume: volume, brightness: brightness), "71% · 40%")
    }

    func testCompactLiveGlyphsFitInsideLiveWings() {
        let usableWing = NotchLayout.liveWingWidth
            - NotchLayout.liveWingOuterInset
            - NotchLayout.liveWingInnerInset
        XCTAssertGreaterThanOrEqual(usableWing, 54)
        XCTAssertEqual(HUDCompactFormatting.percentText(
            HUDVolumeSnapshot(scalar: 1, isMuted: false, canControl: true)
        ), "100%")
        XCTAssertEqual(
            HUDCompactFormatting.volumeIcon(
                HUDVolumeSnapshot(scalar: 1, isMuted: false, canControl: true)
            ),
            "speaker.wave.3.fill"
        )
    }

    func testRefreshDoesNotPublishAfterStop() {
        let volume = DelayedVolumeController()
        let brightness = MockBrightnessController()
        brightness.snapshotValue = HUDBrightnessSnapshot(scalar: 0.11, canControl: true)
        let module = HUDModule(
            volumeController: volume,
            brightnessController: brightness,
            pollInterval: 10_000
        )
        XCTAssertEqual(module.volume, .unavailable)
        module.start()
        module.refresh()
        module.stop()
        let done = expectation(description: "delay elapsed")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            XCTAssertEqual(module.volume, .unavailable)
            XCTAssertEqual(module.brightness, .unavailable)
            done.fulfill()
        }
        wait(for: [done], timeout: 2)
    }
}

final class SystemVolumeControllerTests: XCTestCase {
    func testSnapshotDoesNotCrash() {
        _ = SystemVolumeController().snapshot()
    }

    func testDefaultDeviceResolvesVolumeOrMuteChannels() throws {
        let catalog = AudioOutputCatalog()
        guard let deviceID = catalog.defaultOutputDeviceID() else {
            throw XCTSkip("No default output device on this host")
        }
        let controller = SystemVolumeController()
        let volumeChannels = controller.resolvedOutputVolumeChannels(deviceID: deviceID)
        let muteChannels = controller.resolvedOutputMuteChannels(deviceID: deviceID)
        XCTAssertFalse(volumeChannels.isEmpty || muteChannels.isEmpty, "Expected volume or mute channels")
        for channel in volumeChannels {
            XCTAssertTrue(channel == kAudioObjectPropertyElementMain || channel == 1 || channel == 2)
        }
    }
}

private final class MockBrightnessBackend: BrightnessBackend, @unchecked Sendable {
    var brightness: Float?
    var writeSucceeds = true
    private(set) var readCount = 0
    private(set) var writtenValues: [Float] = []

    func readBrightness() -> Float? {
        readCount += 1
        return brightness
    }

    func writeBrightness(_ scalar: Float) -> Bool {
        writtenValues.append(scalar)
        return writeSucceeds && brightness != nil
    }
}

private struct FakeOnlineDisplayProvider: OnlineDisplayProviding {
    var displays: [OnlineDisplay]
    var mainID: CGDirectDisplayID

    func onlineDisplays() -> [OnlineDisplay] {
        displays
    }

    func mainDisplayID() -> CGDirectDisplayID {
        mainID
    }
}

final class DisplayBrightnessControllerTests: XCTestCase {
    func testSnapshotDoesNotCrash() {
        _ = DisplayBrightnessController().snapshot()
    }

    func testSnapshotPrefersDisplayServicesOverIODisplayConnect() {
        let displayServices = MockBrightnessBackend()
        displayServices.brightness = 0.42
        let ioDisplayConnect = MockBrightnessBackend()
        ioDisplayConnect.brightness = 0.91
        let controller = DisplayBrightnessController(
            displayServices: displayServices,
            ioDisplayConnect: ioDisplayConnect
        )

        let snapshot = controller.snapshot()

        XCTAssertEqual(snapshot.scalar, 0.42, accuracy: 0.001)
        XCTAssertTrue(snapshot.canControl)
        XCTAssertEqual(displayServices.readCount, 1)
        XCTAssertEqual(ioDisplayConnect.readCount, 0)
    }

    func testSnapshotFallsBackToIODisplayConnectWhenDisplayServicesFails() {
        let displayServices = MockBrightnessBackend()
        displayServices.brightness = nil
        let ioDisplayConnect = MockBrightnessBackend()
        ioDisplayConnect.brightness = 0.67
        let controller = DisplayBrightnessController(
            displayServices: displayServices,
            ioDisplayConnect: ioDisplayConnect
        )

        let snapshot = controller.snapshot()

        XCTAssertEqual(snapshot.scalar, 0.67, accuracy: 0.001)
        XCTAssertTrue(snapshot.canControl)
        XCTAssertEqual(displayServices.readCount, 1)
        XCTAssertEqual(ioDisplayConnect.readCount, 1)
    }

    func testSnapshotIsUnavailableWhenBothBackendsFail() {
        let displayServices = MockBrightnessBackend()
        let ioDisplayConnect = MockBrightnessBackend()
        let controller = DisplayBrightnessController(
            displayServices: displayServices,
            ioDisplayConnect: ioDisplayConnect
        )

        XCTAssertEqual(controller.snapshot(), .unavailable)
        XCTAssertEqual(displayServices.readCount, 1)
        XCTAssertEqual(ioDisplayConnect.readCount, 1)
    }

    func testSetBrightnessPrefersDisplayServicesOverIODisplayConnect() {
        let displayServices = MockBrightnessBackend()
        displayServices.brightness = 0.3
        let ioDisplayConnect = MockBrightnessBackend()
        ioDisplayConnect.brightness = 0.3
        let controller = DisplayBrightnessController(
            displayServices: displayServices,
            ioDisplayConnect: ioDisplayConnect
        )

        controller.setBrightnessScalar(0.55)

        XCTAssertEqual(displayServices.writtenValues, [0.55])
        XCTAssertTrue(ioDisplayConnect.writtenValues.isEmpty)
    }

    func testSetBrightnessFallsBackToIODisplayConnectWhenDisplayServicesFails() {
        let displayServices = MockBrightnessBackend()
        displayServices.brightness = nil
        displayServices.writeSucceeds = false
        let ioDisplayConnect = MockBrightnessBackend()
        ioDisplayConnect.brightness = 0.2
        let controller = DisplayBrightnessController(
            displayServices: displayServices,
            ioDisplayConnect: ioDisplayConnect
        )

        controller.setBrightnessScalar(0.4)

        XCTAssertEqual(displayServices.writtenValues, [0.4])
        XCTAssertEqual(ioDisplayConnect.writtenValues, [0.4])
    }

    func testPrefersBuiltInDisplayOverExternalDisplays() {
        let selector = PreferredBrightnessDisplaySelector(
            displays: FakeOnlineDisplayProvider(
                displays: [
                    OnlineDisplay(id: 11, isBuiltIn: false),
                    OnlineDisplay(id: 22, isBuiltIn: true),
                    OnlineDisplay(id: 33, isBuiltIn: false)
                ],
                mainID: 11
            )
        )

        XCTAssertEqual(selector.preferredDisplayID(), 22)
    }

    func testFallsBackToMainDisplayWhenNoBuiltInDisplayIsOnline() {
        let selector = PreferredBrightnessDisplaySelector(
            displays: FakeOnlineDisplayProvider(
                displays: [
                    OnlineDisplay(id: 11, isBuiltIn: false),
                    OnlineDisplay(id: 33, isBuiltIn: false)
                ],
                mainID: 33
            )
        )

        XCTAssertEqual(selector.preferredDisplayID(), 33)
    }

    func testSetBrightnessClampsValuesBelowZero() {
        let displayServices = MockBrightnessBackend()
        displayServices.brightness = 0.5
        let ioDisplayConnect = MockBrightnessBackend()
        let controller = DisplayBrightnessController(
            displayServices: displayServices,
            ioDisplayConnect: ioDisplayConnect
        )

        controller.setBrightnessScalar(-0.25)

        XCTAssertEqual(displayServices.writtenValues, [0])
        XCTAssertTrue(ioDisplayConnect.writtenValues.isEmpty)
    }

    func testSetBrightnessClampsValuesAboveOne() {
        let displayServices = MockBrightnessBackend()
        displayServices.brightness = 0.5
        let ioDisplayConnect = MockBrightnessBackend()
        let controller = DisplayBrightnessController(
            displayServices: displayServices,
            ioDisplayConnect: ioDisplayConnect
        )

        controller.setBrightnessScalar(1.8)

        XCTAssertEqual(displayServices.writtenValues, [1])
        XCTAssertTrue(ioDisplayConnect.writtenValues.isEmpty)
    }

    func testSnapshotClampsOutOfRangeBackendValues() {
        let displayServices = MockBrightnessBackend()
        displayServices.brightness = 1.4
        let ioDisplayConnect = MockBrightnessBackend()
        let controller = DisplayBrightnessController(
            displayServices: displayServices,
            ioDisplayConnect: ioDisplayConnect
        )

        XCTAssertEqual(controller.snapshot().scalar, 1, accuracy: 0.001)

        displayServices.brightness = -0.2
        XCTAssertEqual(controller.snapshot().scalar, 0, accuracy: 0.001)
    }
}
