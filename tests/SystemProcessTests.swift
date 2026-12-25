import XCTest
@testable import MorganizerLib

private final class FakeProcessSampler: SystemProcessSampling {
    var samples: [SystemProcessSample] = []
    var delay: TimeInterval = 0
    private(set) var sampleCount = 0

    func sample() -> [SystemProcessSample] {
        sampleCount += 1
        if delay > 0 {
            Thread.sleep(forTimeInterval: delay)
        }
        return samples
    }
}

private final class FakeProcessTerminator: SystemProcessTerminating {
    private(set) var calls: [(pid: Int32, kind: SystemProcessTermination)] = []
    var succeed = true

    func terminate(pid: Int32, kind: SystemProcessTermination) -> Bool {
        calls.append((pid, kind))
        return succeed
    }
}

private func sample(
    pid: Int32,
    name: String,
    memory: UInt64,
    cpu: Double,
    cpuReady: Bool = true,
    protected: Bool = false
) -> SystemProcessSample {
    SystemProcessSample(
        pid: pid,
        name: name,
        residentBytes: memory,
        cpuPercent: cpu,
        cpuReady: cpuReady,
        isProtected: protected
    )
}

private func makeProcessModule(
    sampler: FakeProcessSampler = FakeProcessSampler(),
    terminator: FakeProcessTerminator = FakeProcessTerminator(),
    pollInterval: TimeInterval = 10_000,
    selfPID: Int32 = 4242
) -> (SystemModule, FakeProcessSampler, FakeProcessTerminator) {
    let module = SystemModule(
        processSampler: sampler,
        processTerminator: terminator,
        pollInterval: 10_000,
        processPollInterval: pollInterval,
        processListLimit: 4,
        selfPID: selfPID
    )
    return (module, sampler, terminator)
}

final class SystemProcessParsingTests: XCTestCase {
    func testSamplesSkipInvalidRecordsAndMarkProtection() {
        let records = [
            SystemProcessRawRecord(pid: 0, name: "kernel_task", residentBytes: 10, cpuTimeTicks: 1),
            SystemProcessRawRecord(pid: 88, name: "  ", residentBytes: 10, cpuTimeTicks: 1),
            SystemProcessRawRecord(pid: 120, name: "Safari", residentBytes: 1_500_000_000, cpuTimeTicks: 50),
            SystemProcessRawRecord(pid: 1, name: "launchd", residentBytes: 20_000_000, cpuTimeTicks: 4),
            SystemProcessRawRecord(pid: 4242, name: "Morganizer", residentBytes: 80_000_000, cpuTimeTicks: 9)
        ]
        let samples = SystemProcessListing.samples(
            records: records,
            previousTicks: [120: 10, 1: 1, 4242: 2],
            elapsedNanoseconds: 1_000_000_000,
            timebaseNumer: 1,
            timebaseDenom: 1,
            selfPID: 4242
        )
        XCTAssertEqual(samples.map(\.pid), [120, 1, 4242])
        XCTAssertEqual(samples[0].name, "Safari")
        XCTAssertFalse(samples[0].isProtected)
        XCTAssertTrue(samples[0].cpuReady)
        XCTAssertEqual(samples[0].cpuPercent, 0.000004, accuracy: 0.0000001)
        XCTAssertTrue(samples[1].isProtected)
        XCTAssertTrue(samples[2].isProtected)
    }

    func testFirstSampleLeavesCPUUnread() {
        let samples = SystemProcessListing.samples(
            records: [
                SystemProcessRawRecord(pid: 50, name: "Notes", residentBytes: 12_000_000, cpuTimeTicks: 99)
            ],
            previousTicks: [:],
            elapsedNanoseconds: 0,
            timebaseNumer: 1,
            timebaseDenom: 1,
            selfPID: 9
        )
        XCTAssertEqual(samples.count, 1)
        XCTAssertFalse(samples[0].cpuReady)
        XCTAssertEqual(samples[0].cpuText, "—")
    }

    func testCPUPercentConvertsMachTicks() {
        // Apple silicon timebase 125/3: 24_000 ticks = 1_000_000 ns.
        let percent = SystemProcessCPUMath.percent(
            previousTicks: 0,
            currentTicks: 24_000,
            elapsedNanoseconds: 2_000_000,
            numer: 125,
            denom: 3
        )
        XCTAssertEqual(percent, 50, accuracy: 0.001)
        XCTAssertEqual(
            SystemProcessCPUMath.percent(
                previousTicks: 10,
                currentTicks: 4,
                elapsedNanoseconds: 1_000,
                numer: 1,
                denom: 1
            ),
            0
        )
        XCTAssertEqual(SystemProcessCPUMath.nanoseconds(ticks: 24_000, numer: 125, denom: 3), 1_000_000)
    }
}

final class SystemProcessSortingTests: XCTestCase {
    private let processes = [
        sample(pid: 10, name: "Chrome", memory: 1_400_000_000, cpu: 12),
        sample(pid: 11, name: "Safari", memory: 420_000_000, cpu: 38),
        sample(pid: 12, name: "Mail", memory: 420_000_000, cpu: 4),
        sample(pid: 13, name: "Music", memory: 90_000_000, cpu: 38)
    ]

    func testSortByMemoryThenName() {
        let ranked = SystemProcessListing.ranked(processes, by: .memory, limit: 3)
        XCTAssertEqual(ranked.map(\.name), ["Chrome", "Mail", "Safari"])
    }

    func testSortByCPUThenMemory() {
        let ranked = SystemProcessListing.ranked(processes, by: .cpu, limit: 3)
        XCTAssertEqual(ranked.map(\.name), ["Safari", "Music", "Chrome"])
    }

    func testRankedHonorsLimitAndEmptyLimit() {
        XCTAssertEqual(SystemProcessListing.ranked(processes, by: .memory, limit: 1).map(\.pid), [10])
        XCTAssertTrue(SystemProcessListing.ranked(processes, by: .cpu, limit: 0).isEmpty)
    }
}

final class SystemProcessFormattingTests: XCTestCase {
    func testMemoryUsesGigabytesAndMegabytes() {
        XCTAssertEqual(SystemProcessFormatting.memory(1_503_238_554), "1.4 GB")
        XCTAssertEqual(SystemProcessFormatting.memory(440_401_920), "420 MB")
        XCTAssertEqual(SystemProcessFormatting.memory(1_073_741_824), "1.0 GB")
        XCTAssertEqual(SystemProcessFormatting.memory(0), "0 MB")
        XCTAssertEqual(SystemProcessFormatting.memory(1_572_864), "1.5 MB")
    }

    func testCPURoundsToWholePercent() {
        XCTAssertEqual(SystemProcessFormatting.cpu(37.6), "38%")
        XCTAssertEqual(SystemProcessFormatting.cpu(0), "0%")
        XCTAssertEqual(SystemProcessFormatting.cpu(-4), "0%")
        XCTAssertEqual(SystemProcessFormatting.cpu(128.2), "128%")
    }
}

final class SystemProcessProtectionTests: XCTestCase {
    func testProtectsKernelLaunchdAndLowPIDs() {
        XCTAssertTrue(SystemProcessProtection.isProtected(pid: 0, name: "kernel_task", selfPID: 99))
        XCTAssertTrue(SystemProcessProtection.isProtected(pid: 1, name: "launchd", selfPID: 99))
        XCTAssertTrue(SystemProcessProtection.isProtected(pid: 80, name: "WindowServer", selfPID: 99))
        XCTAssertTrue(SystemProcessProtection.isProtected(pid: 81, name: "loginwindow", selfPID: 99))
        XCTAssertTrue(SystemProcessProtection.isProtected(pid: 99, name: "Safari", selfPID: 99))
        XCTAssertTrue(SystemProcessProtection.isProtected(pid: 120, name: "Morganizer", selfPID: 99))
        XCTAssertFalse(SystemProcessProtection.isProtected(pid: 120, name: "Safari", selfPID: 99))
        XCTAssertFalse(SystemProcessProtection.isProtected(pid: 121, name: "Finder", selfPID: 99))
    }
}

final class SystemProcessModuleTests: XCTestCase {
    func testInspectionStartsOnlyWhenVisibleAndStopsWhenHidden() {
        let sampler = FakeProcessSampler()
        sampler.samples = [sample(pid: 10, name: "Safari", memory: 420_000_000, cpu: 8)]
        let (module, _, _) = makeProcessModule(sampler: sampler)

        module.start()
        XCTAssertFalse(module.processInspectionActive)
        XCTAssertEqual(sampler.sampleCount, 0)

        module.setProcessInspectionVisible(true)
        let started = expectation(description: "processes published")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            XCTAssertTrue(module.processInspectionActive)
            XCTAssertEqual(module.rankedProcesses.map(\.name), ["Safari"])
            XCTAssertGreaterThanOrEqual(sampler.sampleCount, 1)
            module.setProcessInspectionVisible(false)
            XCTAssertFalse(module.processInspectionActive)
            XCTAssertTrue(module.rankedProcesses.isEmpty)
            let countAfterHide = sampler.sampleCount
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                XCTAssertEqual(sampler.sampleCount, countAfterHide)
                module.stop()
                started.fulfill()
            }
        }
        wait(for: [started], timeout: 2)
    }

    func testHiddenInspectionDoesNotPublishLateSamples() {
        let sampler = FakeProcessSampler()
        sampler.delay = 0.15
        sampler.samples = [sample(pid: 10, name: "Safari", memory: 420_000_000, cpu: 8)]
        let (module, _, _) = makeProcessModule(sampler: sampler)
        module.setProcessInspectionVisible(true)
        module.setProcessInspectionVisible(false)
        let done = expectation(description: "late sample ignored")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            XCTAssertTrue(module.rankedProcesses.isEmpty)
            XCTAssertFalse(module.processInspectionActive)
            done.fulfill()
        }
        wait(for: [done], timeout: 2)
    }

    func testSortToggleReranksPublishedProcesses() {
        let sampler = FakeProcessSampler()
        sampler.samples = [
            sample(pid: 10, name: "Chrome", memory: 1_400_000_000, cpu: 12),
            sample(pid: 11, name: "Safari", memory: 420_000_000, cpu: 38)
        ]
        let (module, _, _) = makeProcessModule(sampler: sampler)
        module.setProcessInspectionVisible(true)
        let done = expectation(description: "sorted")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            XCTAssertEqual(module.rankedProcesses.map(\.name), ["Chrome", "Safari"])
            module.setProcessSort(.cpu)
            XCTAssertEqual(module.processSort, .cpu)
            XCTAssertEqual(module.rankedProcesses.map(\.name), ["Safari", "Chrome"])
            module.setProcessInspectionVisible(false)
            done.fulfill()
        }
        wait(for: [done], timeout: 2)
    }

    func testQuitDispatchesTerminateAndSkipsProtectedProcesses() {
        let sampler = FakeProcessSampler()
        sampler.samples = [
            sample(pid: 11, name: "Safari", memory: 420_000_000, cpu: 8),
            sample(pid: 1, name: "launchd", memory: 20_000_000, cpu: 0, protected: true),
            sample(pid: 80, name: "WindowServer", memory: 90_000_000, cpu: 3, protected: false)
        ]
        let terminator = FakeProcessTerminator()
        let (module, _, _) = makeProcessModule(sampler: sampler, terminator: terminator)
        module.setProcessInspectionVisible(true)
        let done = expectation(description: "quit dispatch")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            module.requestQuit(pid: 11)
            module.requestQuit(pid: 1)
            module.requestQuit(pid: 80)
            module.requestQuit(pid: 999)
            XCTAssertEqual(terminator.calls.map(\.pid), [11])
            XCTAssertEqual(terminator.calls.map(\.kind), [.quit])
            module.setProcessInspectionVisible(false)
            done.fulfill()
        }
        wait(for: [done], timeout: 2)
    }

    func testForceQuitRequiresConfirmationAndUsesForceKind() {
        let sampler = FakeProcessSampler()
        sampler.samples = [
            sample(pid: 11, name: "Safari", memory: 420_000_000, cpu: 8),
            sample(pid: 77, name: "loginwindow", memory: 30_000_000, cpu: 0, protected: true)
        ]
        let terminator = FakeProcessTerminator()
        let (module, _, _) = makeProcessModule(sampler: sampler, terminator: terminator)
        module.setProcessInspectionVisible(true)
        let done = expectation(description: "force quit")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            module.requestForceQuit(pid: 77)
            XCTAssertNil(module.pendingForceQuit)
            module.requestForceQuit(pid: 11)
            XCTAssertEqual(module.pendingForceQuit?.name, "Safari")
            XCTAssertTrue(terminator.calls.isEmpty)
            module.cancelForceQuit()
            XCTAssertNil(module.pendingForceQuit)
            XCTAssertTrue(terminator.calls.isEmpty)
            module.requestForceQuit(pid: 11)
            module.confirmForceQuit()
            XCTAssertNil(module.pendingForceQuit)
            XCTAssertEqual(terminator.calls.map(\.pid), [11])
            XCTAssertEqual(terminator.calls.map(\.kind), [.forceQuit])
            module.setProcessInspectionVisible(false)
            done.fulfill()
        }
        wait(for: [done], timeout: 2)
    }

    func testFailedQuitPublishesErrorWithoutCallingRealTerminator() {
        let sampler = FakeProcessSampler()
        sampler.samples = [sample(pid: 11, name: "Safari", memory: 420_000_000, cpu: 8)]
        let terminator = FakeProcessTerminator()
        terminator.succeed = false
        let (module, _, _) = makeProcessModule(sampler: sampler, terminator: terminator)
        module.setProcessInspectionVisible(true)
        let done = expectation(description: "failed quit")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            module.requestQuit(pid: 11)
            XCTAssertEqual(module.lastTerminationFailure, "Could not quit Safari.")
            module.setProcessInspectionVisible(false)
            done.fulfill()
        }
        wait(for: [done], timeout: 2)
    }

    func testStopClearsProcessInspection() {
        let sampler = FakeProcessSampler()
        sampler.samples = [sample(pid: 11, name: "Safari", memory: 420_000_000, cpu: 8)]
        let (module, _, _) = makeProcessModule(sampler: sampler)
        module.start()
        module.setProcessInspectionVisible(true)
        module.stop()
        XCTAssertFalse(module.processInspectionActive)
        XCTAssertTrue(module.rankedProcesses.isEmpty)
        XCTAssertNil(module.pendingForceQuit)
    }
}

final class DarwinSystemProcessSamplerTests: XCTestCase {
    func testLiveSamplerReturnsNamedProcessesWithoutTerminating() {
        let sampler = DarwinSystemProcessSampler()
        _ = sampler.sample()
        Thread.sleep(forTimeInterval: 0.08)
        let samples = sampler.sample()
        XCTAssertFalse(samples.isEmpty)
        XCTAssertTrue(samples.contains { $0.pid > 1 && !$0.name.isEmpty })
        let selfPID = ProcessInfo.processInfo.processIdentifier
        XCTAssertTrue(samples.contains { $0.pid == selfPID && $0.isProtected })
        let ranked = SystemProcessListing.ranked(samples, by: .memory, limit: 4)
        XCTAssertLessThanOrEqual(ranked.count, 4)
        if ranked.count >= 2 {
            XCTAssertGreaterThanOrEqual(ranked[0].residentBytes, ranked[1].residentBytes)
        }
    }
}
