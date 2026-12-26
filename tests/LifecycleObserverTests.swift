import XCTest
@testable import MorganizerLib

private final class LifecycleSpy: LifecycleClient {
    private(set) var inactiveCount = 0
    private(set) var activeCount = 0

    func lifecycleDidBecomeInactive() {
        inactiveCount += 1
    }

    func lifecycleDidBecomeActive() {
        activeCount += 1
    }
}

final class LifecycleObserverTests: XCTestCase {
    func testInactiveReasonsStackUntilEveryWakeEvent() {
        let observer = LifecycleObserver()
        let spy = LifecycleSpy()
        observer.addClient(spy)

        observer.handle(.screenDidLock)
        observer.handle(.screensDidSleep)
        observer.handle(.systemWillSleep)
        observer.handle(.sessionDidResignActive)
        XCTAssertFalse(observer.isActive)
        XCTAssertEqual(spy.inactiveCount, 1)
        XCTAssertEqual(spy.activeCount, 0)

        observer.handle(.screenDidUnlock)
        observer.handle(.screensDidWake)
        observer.handle(.systemDidWake)
        XCTAssertFalse(observer.isActive)
        XCTAssertEqual(spy.activeCount, 0)

        observer.handle(.sessionDidBecomeActive)
        XCTAssertTrue(observer.isActive)
        XCTAssertEqual(spy.inactiveCount, 1)
        XCTAssertEqual(spy.activeCount, 1)
    }

    func testDuplicateSleepDoesNotRenotifyClients() {
        let observer = LifecycleObserver()
        let spy = LifecycleSpy()
        observer.addClient(spy)

        observer.handle(.screensDidSleep)
        observer.handle(.screensDidSleep)
        XCTAssertEqual(spy.inactiveCount, 1)

        observer.handle(.screensDidWake)
        observer.handle(.screensDidWake)
        XCTAssertEqual(spy.activeCount, 1)
    }

    func testClientAddedWhileInactiveIsPausedImmediately() {
        let observer = LifecycleObserver()
        observer.handle(.screenDidLock)
        let spy = LifecycleSpy()
        observer.addClient(spy)
        XCTAssertEqual(spy.inactiveCount, 1)
        XCTAssertEqual(spy.activeCount, 0)

        observer.handle(.screenDidUnlock)
        XCTAssertEqual(spy.activeCount, 1)
    }

    func testRepeatingTimerSuspendsAndRefreshesOnceOnResume() {
        let observer = LifecycleObserver()
        var fires = 0
        let timer = RepeatingTimer.schedule(interval: 0.05, lifecycle: observer) {
            fires += 1
        }
        defer { timer.invalidate() }

        RunLoop.current.run(until: Date().addingTimeInterval(0.18))
        XCTAssertGreaterThanOrEqual(fires, 2)

        let beforePause = fires
        observer.handle(.screensDidSleep)
        RunLoop.current.run(until: Date().addingTimeInterval(0.18))
        XCTAssertEqual(fires, beforePause)

        observer.handle(.screensDidWake)
        XCTAssertEqual(fires, beforePause + 1)

        RunLoop.current.run(until: Date().addingTimeInterval(0.18))
        XCTAssertGreaterThan(fires, beforePause + 1)
    }

    func testTimerScheduledWhileInactiveWaitsForResumeRefresh() {
        let observer = LifecycleObserver()
        observer.handle(.sessionDidResignActive)
        var fires = 0
        let timer = RepeatingTimer.schedule(interval: 0.05, lifecycle: observer) {
            fires += 1
        }
        defer { timer.invalidate() }

        RunLoop.current.run(until: Date().addingTimeInterval(0.12))
        XCTAssertEqual(fires, 0)

        observer.handle(.sessionDidBecomeActive)
        XCTAssertEqual(fires, 1)
    }

    func testInvalidateStopsResumeRefresh() {
        let observer = LifecycleObserver()
        var fires = 0
        let timer = RepeatingTimer.schedule(interval: 10, lifecycle: observer) {
            fires += 1
        }
        observer.handle(.screenDidLock)
        timer.invalidate()
        observer.handle(.screenDidUnlock)
        XCTAssertEqual(fires, 0)
        XCTAssertFalse(timer.isValid)
    }
}
