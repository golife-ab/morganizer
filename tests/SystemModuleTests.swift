import SwiftUI
import XCTest
@testable import MorganizerLib

private final class FakeSystemSampler: SystemMetricsSampling {
    var snapshot = SystemMetricsSnapshot(
        cpuFraction: 0.42,
        memoryFraction: SystemMemoryMath.pressureFraction(freePercent: 46),
        diskFraction: 0.33,
        diskUsedBytes: 200_000_000_000,
        diskTotalBytes: 500_000_000_000,
        processorCount: 8,
        cpuReady: true
    )
    var delay: TimeInterval = 0
    private(set) var sampleCount = 0

    func sample() -> SystemMetricsSnapshot {
        sampleCount += 1
        if delay > 0 {
            Thread.sleep(forTimeInterval: delay)
        }
        return snapshot
    }
}

private final class FakeSleepAssertion: SleepAssertionControlling {
    private(set) var isHeld = false
    private(set) var acquireCount = 0
    private(set) var releaseCount = 0
    var acquireSucceeds = true

    func acquirePreventDisplaySleep() -> Bool {
        acquireCount += 1
        guard acquireSucceeds else { return false }
        isHeld = true
        return true
    }

    func releasePreventDisplaySleep() {
        if isHeld {
            releaseCount += 1
        }
        isHeld = false
    }
}

private final class FakeKeyboardLock: KeyboardLocking {
    private(set) var isLocking = false
    private(set) var startCount = 0
    private(set) var stopCount = 0
    var startSucceeds = true

    func startLocking() -> Bool {
        startCount += 1
        guard startSucceeds else { return false }
        isLocking = true
        return true
    }

    func stopLocking() {
        if isLocking {
            stopCount += 1
        }
        isLocking = false
    }
}

private final class FakeAccessibilityTrust: AccessibilityTrustChecking {
    var isTrusted = true
    var promptResult = true
    private(set) var promptCount = 0

    func promptIfNeeded() -> Bool {
        promptCount += 1
        if promptResult {
            isTrusted = true
        }
        return isTrusted
    }
}

private func makeModule(
    sampler: FakeSystemSampler = FakeSystemSampler(),
    sleep: FakeSleepAssertion = FakeSleepAssertion(),
    lock: FakeKeyboardLock = FakeKeyboardLock(),
    accessibility: FakeAccessibilityTrust = FakeAccessibilityTrust(),
    pollInterval: TimeInterval = 10_000,
    cleaningDuration: Int = 5,
    holdDuration: TimeInterval = 0.25
) -> (SystemModule, FakeSystemSampler, FakeSleepAssertion, FakeKeyboardLock, FakeAccessibilityTrust) {
    let module = SystemModule(
        sampler: sampler,
        sleepAssertion: sleep,
        keyboardLock: lock,
        accessibility: accessibility,
        pollInterval: pollInterval,
        keyboardCleaningDurationSeconds: cleaningDuration,
        holdToUnlockDuration: holdDuration
    )
    return (module, sampler, sleep, lock, accessibility)
}

final class SystemMetricsMathTests: XCTestCase {
    func testCPUUsageFromTickDelta() {
        let previous = [
            SystemCPUTickSample(user: 10, system: 10, idle: 80, nice: 0),
            SystemCPUTickSample(user: 20, system: 5, idle: 75, nice: 0)
        ]
        let current = [
            SystemCPUTickSample(user: 30, system: 20, idle: 90, nice: 0),
            SystemCPUTickSample(user: 40, system: 15, idle: 85, nice: 0)
        ]
        // used delta 60, total delta 80
        XCTAssertEqual(SystemCPUMath.usage(previous: previous, current: current), 0.75, accuracy: 0.0001)
    }

    func testCPUUsageHandlesTickWraparound() {
        let previous = [SystemCPUTickSample(user: UInt32.max - 9, system: 0, idle: 0, nice: 0)]
        let current = [SystemCPUTickSample(user: 10, system: 0, idle: 20, nice: 0)]
        XCTAssertEqual(SystemCPUMath.usage(previous: previous, current: current), 0.5, accuracy: 0.0001)
    }

    func testCPUUsageZeroWhenCountsMismatchOrIdle() {
        XCTAssertEqual(SystemCPUMath.usage(previous: [], current: []), 0)
        let sample = [SystemCPUTickSample(user: 1, system: 1, idle: 1, nice: 0)]
        XCTAssertEqual(SystemCPUMath.usage(previous: sample, current: sample), 0)
        XCTAssertEqual(
            SystemCPUMath.usage(
                previous: sample,
                current: sample + sample
            ),
            0
        )
    }

    func testMemoryPressureInvertsSystemWideFreePercentage() {
        XCTAssertEqual(SystemMemoryMath.pressureFraction(freePercent: 46), 0.54)
        XCTAssertEqual(SystemMemoryMath.pressureFraction(freePercent: 43), 0.57)
        XCTAssertEqual(SystemMemoryMath.pressureFraction(freePercent: 0), 1)
        XCTAssertEqual(SystemMemoryMath.pressureFraction(freePercent: 100), 0)
    }

    func testUnavailableMemoryPressureIsDistinctFromZero() {
        XCTAssertNil(SystemMemoryMath.pressureFraction(freePercent: -1))
        XCTAssertNil(SystemMemoryMath.pressureFraction(freePercent: 101))
        var snapshot = SystemMetricsSnapshot.idle
        XCTAssertEqual(snapshot.memoryPercentText, "—")
        snapshot.memoryFraction = SystemMemoryMath.pressureFraction(freePercent: 100)
        XCTAssertEqual(snapshot.memoryPercentText, "0%")
    }

    func testDiskUsedFractionClampsAvailable() {
        XCTAssertEqual(SystemDiskMath.usedBytes(availableBytes: 25, totalBytes: 100), 75)
        XCTAssertEqual(SystemDiskMath.usedFraction(availableBytes: 25, totalBytes: 100), 0.75, accuracy: 0.0001)
        XCTAssertEqual(SystemDiskMath.usedFraction(availableBytes: 150, totalBytes: 100), 0)
        XCTAssertEqual(SystemDiskMath.usedFraction(availableBytes: -4, totalBytes: 100), 1)
        XCTAssertEqual(SystemDiskMath.usedFraction(availableBytes: 10, totalBytes: 0), 0)
    }

    func testPercentAndGigabyteFormatting() {
        XCTAssertEqual(SystemMetricsFormatting.percent(0.456), 46)
        XCTAssertEqual(SystemMetricsFormatting.percent(-1), 0)
        XCTAssertEqual(SystemMetricsFormatting.percent(1.4), 100)
        XCTAssertEqual(SystemMetricsFormatting.gigabytes(1_073_741_824), "1.0 GB")
    }

    func testCompactStatusQuietWhenIdle() {
        XCTAssertNil(
            SystemMetricsFormatting.compactStatus(
                preventSleepEnabled: false,
                keyboardCleaningActive: false,
                keyboardCleaningRemainingSeconds: 12
            )
        )
        XCTAssertEqual(
            SystemMetricsFormatting.compactStatus(
                preventSleepEnabled: true,
                keyboardCleaningActive: false,
                keyboardCleaningRemainingSeconds: 0
            ),
            "Awake"
        )
        XCTAssertEqual(
            SystemMetricsFormatting.compactStatus(
                preventSleepEnabled: false,
                keyboardCleaningActive: true,
                keyboardCleaningRemainingSeconds: 9
            ),
            "Keys 9s"
        )
        XCTAssertEqual(
            SystemMetricsFormatting.compactStatus(
                preventSleepEnabled: true,
                keyboardCleaningActive: true,
                keyboardCleaningRemainingSeconds: 4
            ),
            "Awake · Keys 4s"
        )
    }

    func testSnapshotClampsFractions() {
        let snapshot = SystemMetricsSnapshot(
            cpuFraction: 1.8,
            memoryFraction: -0.2,
            diskFraction: 0.5,
            diskUsedBytes: 1,
            diskTotalBytes: 2,
            processorCount: 4,
            cpuReady: true
        )
        XCTAssertEqual(snapshot.cpuFraction, 1)
        XCTAssertEqual(snapshot.memoryFraction, 0)
        XCTAssertEqual(snapshot.cpuPercent, 100)
        XCTAssertEqual(snapshot.diskPercent, 50)
    }
}

final class SystemModuleTests: XCTestCase {
    func testConformsToModuleContract() {
        let module = SystemModule()
        XCTAssertEqual(module.id, "system")
        XCTAssertEqual(module.title, "System")
        XCTAssertEqual(module.systemImage, "gauge.with.dots.needle.67percent")
        _ = module.compactContent()
        _ = module.expandedContent()
        _ = module.settingsContent()
    }

    func testStartStopLifecycle() {
        let (module, _, _, _, _) = makeModule()
        module.start()
        module.start()
        module.stop()
        module.stop()
        XCTAssertTrue(module.isEnabled)
        XCTAssertFalse(module.preventSleepEnabled)
        XCTAssertFalse(module.keyboardCleaningActive)
    }

    func testRefreshPublishesFakeMetrics() {
        let sampler = FakeSystemSampler()
        let (module, _, _, _, _) = makeModule(sampler: sampler)
        module.start()
        let done = expectation(description: "metrics published")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            XCTAssertEqual(module.metrics.cpuPercent, 42)
            XCTAssertEqual(module.metrics.memoryPercent, 54)
            XCTAssertEqual(module.metrics.memoryPercentText, "54%")
            XCTAssertEqual(module.metrics.diskPercent, 33)
            XCTAssertEqual(module.metrics.processorCount, 8)
            XCTAssertGreaterThanOrEqual(sampler.sampleCount, 1)
            module.stop()
            done.fulfill()
        }
        wait(for: [done], timeout: 2)
    }

    func testMetricsPollOnlyWhilePanelVisible() {
        let sampler = FakeSystemSampler()
        let module = SystemModule(
            sampler: sampler,
            pollInterval: 0.05
        )
        module.start()
        let hidden = expectation(description: "hidden panel stays quiet")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            let afterStart = sampler.sampleCount
            XCTAssertGreaterThanOrEqual(afterStart, 1)
            XCTAssertFalse(module.metricsPanelVisible)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                XCTAssertEqual(sampler.sampleCount, afterStart)
                module.setMetricsPanelVisible(true)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    XCTAssertTrue(module.metricsPanelVisible)
                    XCTAssertGreaterThan(sampler.sampleCount, afterStart)
                    module.setMetricsPanelVisible(false)
                    let afterHide = sampler.sampleCount
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                        XCTAssertFalse(module.metricsPanelVisible)
                        XCTAssertEqual(sampler.sampleCount, afterHide)
                        module.stop()
                        hidden.fulfill()
                    }
                }
            }
        }
        wait(for: [hidden], timeout: 3)
    }

    func testRefreshDoesNotPublishAfterStop() {
        let sampler = FakeSystemSampler()
        sampler.delay = 0.15
        sampler.snapshot = SystemMetricsSnapshot(
            cpuFraction: 0.99,
            memoryFraction: 0.99,
            diskFraction: 0.99,
            diskUsedBytes: 1,
            diskTotalBytes: 2,
            processorCount: 2,
            cpuReady: true
        )
        let (module, _, _, _, _) = makeModule(sampler: sampler)
        XCTAssertEqual(module.metrics, .idle)
        module.start()
        module.refresh()
        module.stop()
        let done = expectation(description: "delay elapsed")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            XCTAssertEqual(module.metrics, .idle)
            done.fulfill()
        }
        wait(for: [done], timeout: 2)
    }

    func testPreventSleepAcquiresAndReleasesAssertion() {
        let sleep = FakeSleepAssertion()
        let (module, _, _, _, _) = makeModule(sleep: sleep)
        module.setPreventSleepEnabled(true)
        XCTAssertTrue(module.preventSleepEnabled)
        XCTAssertTrue(sleep.isHeld)
        XCTAssertEqual(sleep.acquireCount, 1)
        XCTAssertTrue(module.showsCompactStatus)
        XCTAssertTrue(module.showsCompactLiveActivity)
        XCTAssertEqual(module.compactStatusText, "Awake")

        module.setPreventSleepEnabled(false)
        XCTAssertFalse(module.preventSleepEnabled)
        XCTAssertFalse(sleep.isHeld)
        XCTAssertEqual(sleep.releaseCount, 1)
        XCTAssertFalse(module.showsCompactStatus)
        XCTAssertNil(module.compactStatusText)
    }

    func testPreventSleepStaysOffWhenAssertionFails() {
        let sleep = FakeSleepAssertion()
        sleep.acquireSucceeds = false
        let (module, _, _, _, _) = makeModule(sleep: sleep)
        module.togglePreventSleep()
        XCTAssertFalse(module.preventSleepEnabled)
        XCTAssertFalse(sleep.isHeld)
        XCTAssertFalse(module.showsCompactStatus)
    }

    func testStopReleasesPreventSleep() {
        let sleep = FakeSleepAssertion()
        let (module, _, _, _, _) = makeModule(sleep: sleep)
        module.start()
        module.setPreventSleepEnabled(true)
        module.stop()
        XCTAssertFalse(module.preventSleepEnabled)
        XCTAssertFalse(sleep.isHeld)
        XCTAssertGreaterThanOrEqual(sleep.releaseCount, 1)
    }

    func testKeyboardCleaningRequiresAccessibilityAndDoesNotLock() {
        let lock = FakeKeyboardLock()
        let accessibility = FakeAccessibilityTrust()
        accessibility.isTrusted = false
        accessibility.promptResult = false
        let (module, _, _, _, _) = makeModule(lock: lock, accessibility: accessibility)

        module.setKeyboardCleaningEnabled(true)

        XCTAssertFalse(module.keyboardCleaningActive)
        XCTAssertTrue(module.accessibilityNeeded)
        XCTAssertEqual(lock.startCount, 0)
        XCTAssertFalse(lock.isLocking)
        XCTAssertGreaterThanOrEqual(accessibility.promptCount, 1)
        XCTAssertFalse(module.showsCompactStatus)
    }

    func testKeyboardCleaningStartsWhenTrusted() {
        let lock = FakeKeyboardLock()
        let (module, _, _, _, _) = makeModule(lock: lock, cleaningDuration: 8)
        module.setKeyboardCleaningEnabled(true)
        XCTAssertTrue(module.keyboardCleaningActive)
        XCTAssertEqual(module.keyboardCleaningRemainingSeconds, 8)
        XCTAssertTrue(lock.isLocking)
        XCTAssertEqual(module.compactStatusText, "Keys 8s")
        module.unlockKeyboardCleaning()
    }

    func testKeyboardCleaningDoesNotStayActiveWhenTapFails() {
        let lock = FakeKeyboardLock()
        lock.startSucceeds = false
        let (module, _, _, _, _) = makeModule(lock: lock)
        module.setKeyboardCleaningEnabled(true)
        XCTAssertFalse(module.keyboardCleaningActive)
        XCTAssertTrue(module.keyboardLockFailed)
        XCTAssertFalse(lock.isLocking)
        XCTAssertFalse(module.showsCompactStatus)
    }

    func testCountdownUnlocksKeyboard() {
        let lock = FakeKeyboardLock()
        let (module, _, _, _, _) = makeModule(lock: lock, cleaningDuration: 2)
        module.setKeyboardCleaningEnabled(true)
        module.advanceKeyboardCleaningSecondForTesting()
        XCTAssertEqual(module.keyboardCleaningRemainingSeconds, 1)
        XCTAssertTrue(module.keyboardCleaningActive)
        module.advanceKeyboardCleaningSecondForTesting()
        XCTAssertFalse(module.keyboardCleaningActive)
        XCTAssertFalse(lock.isLocking)
        XCTAssertEqual(module.keyboardCleaningRemainingSeconds, 0)
    }

    func testClickUnlockReleasesKeyboard() {
        let lock = FakeKeyboardLock()
        let (module, _, _, _, _) = makeModule(lock: lock)
        module.setKeyboardCleaningEnabled(true)
        module.unlockKeyboardCleaning()
        XCTAssertFalse(module.keyboardCleaningActive)
        XCTAssertFalse(lock.isLocking)
        XCTAssertGreaterThanOrEqual(lock.stopCount, 1)
    }

    func testHoldToUnlockReleasesKeyboard() {
        let lock = FakeKeyboardLock()
        let (module, _, _, _, _) = makeModule(lock: lock, holdDuration: 0.2)
        module.setKeyboardCleaningEnabled(true)
        module.beginHoldToUnlock()
        let done = expectation(description: "hold unlock")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            XCTAssertFalse(module.keyboardCleaningActive)
            XCTAssertFalse(lock.isLocking)
            done.fulfill()
        }
        wait(for: [done], timeout: 2)
    }

    func testCancelHoldKeepsKeyboardLocked() {
        let lock = FakeKeyboardLock()
        let (module, _, _, _, _) = makeModule(lock: lock, holdDuration: 0.3)
        module.setKeyboardCleaningEnabled(true)
        module.beginHoldToUnlock()
        module.cancelHoldToUnlock()
        let done = expectation(description: "hold cancelled")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            XCTAssertTrue(module.keyboardCleaningActive)
            XCTAssertTrue(lock.isLocking)
            module.unlockKeyboardCleaning()
            done.fulfill()
        }
        wait(for: [done], timeout: 2)
    }

    func testStopUnlocksKeyboardCleaning() {
        let lock = FakeKeyboardLock()
        let (module, _, _, _, _) = makeModule(lock: lock)
        module.start()
        module.setKeyboardCleaningEnabled(true)
        module.stop()
        XCTAssertFalse(module.keyboardCleaningActive)
        XCTAssertFalse(lock.isLocking)
        XCTAssertFalse(module.showsCompactStatus)
    }

    func testToggleOffKeyboardCleaningUnlocks() {
        let lock = FakeKeyboardLock()
        let (module, _, _, _, _) = makeModule(lock: lock)
        module.toggleKeyboardCleaning()
        XCTAssertTrue(module.keyboardCleaningActive)
        module.toggleKeyboardCleaning()
        XCTAssertFalse(module.keyboardCleaningActive)
        XCTAssertFalse(lock.isLocking)
    }

    func testRevokedAccessibilityUnlocksDuringCountdown() {
        let lock = FakeKeyboardLock()
        let accessibility = FakeAccessibilityTrust()
        let (module, _, _, _, _) = makeModule(lock: lock, accessibility: accessibility, cleaningDuration: 10)
        module.setKeyboardCleaningEnabled(true)
        accessibility.isTrusted = false
        module.advanceKeyboardCleaningSecondForTesting()
        XCTAssertFalse(module.keyboardCleaningActive)
        XCTAssertTrue(module.accessibilityNeeded)
        XCTAssertFalse(lock.isLocking)
    }

    func testRequestAccessibilityStartsCleaningWhenGranted() {
        let lock = FakeKeyboardLock()
        let accessibility = FakeAccessibilityTrust()
        accessibility.isTrusted = false
        accessibility.promptResult = true
        let (module, _, _, _, _) = makeModule(lock: lock, accessibility: accessibility)
        module.setKeyboardCleaningEnabled(true)
        XCTAssertTrue(module.accessibilityNeeded)
        module.requestAccessibilityAccess()
        XCTAssertFalse(module.accessibilityNeeded)
        XCTAssertTrue(module.keyboardCleaningActive)
        XCTAssertTrue(lock.isLocking)
        module.unlockKeyboardCleaning()
    }

    func testCompactStaysQuietUntilToggleActive() {
        let (module, _, _, _, _) = makeModule()
        XCTAssertFalse(module.showsCompactStatus)
        XCTAssertFalse(module.showsCompactLiveActivity)
        XCTAssertNil(module.compactStatusText)
        module.setPreventSleepEnabled(true)
        module.setKeyboardCleaningEnabled(true)
        XCTAssertEqual(module.compactStatusText, "Awake · Keys 5s")
        XCTAssertTrue(module.showsCompactLiveActivity)
        module.stop()
    }
}

final class DarwinSystemMetricsSamplerTests: XCTestCase {
    func testLiveSamplerReturnsBoundedFractions() {
        let sampler = DarwinSystemMetricsSampler()
        _ = sampler.sample()
        Thread.sleep(forTimeInterval: 0.05)
        let snapshot = sampler.sample()
        XCTAssertGreaterThanOrEqual(snapshot.cpuFraction, 0)
        XCTAssertLessThanOrEqual(snapshot.cpuFraction, 1)
        XCTAssertTrue((0...1).contains(snapshot.memoryFraction ?? -1))
        XCTAssertGreaterThan(snapshot.diskTotalBytes, 0)
        XCTAssertGreaterThanOrEqual(snapshot.diskFraction, 0)
        XCTAssertLessThanOrEqual(snapshot.diskFraction, 1)
        XCTAssertGreaterThan(snapshot.processorCount, 0)
        XCTAssertTrue(snapshot.cpuReady)
    }
}
