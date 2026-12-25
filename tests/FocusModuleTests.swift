import SwiftUI
import XCTest
@testable import MorganizerLib

private final class MockFocusCalendar: FocusCalendarProviding {
    var nextEvent: NextCalendarEvent?
    var accessDenied = false
    private(set) var loadCount = 0

    func loadNextEvent(after date: Date, completion: @escaping (NextCalendarEvent?, Bool) -> Void) {
        loadCount += 1
        DispatchQueue.main.async {
            completion(self.nextEvent, self.accessDenied)
        }
    }
}

final class FocusTimeFormattingTests: XCTestCase {
    func testClockStringFormatsMinutesAndSeconds() {
        XCTAssertEqual(FocusTimeFormatting.clockString(totalSeconds: 0), "00:00")
        XCTAssertEqual(FocusTimeFormatting.clockString(totalSeconds: 65), "01:05")
        XCTAssertEqual(FocusTimeFormatting.clockString(totalSeconds: 25 * 60), "25:00")
    }

    func testClockStringClampsNegative() {
        XCTAssertEqual(FocusTimeFormatting.clockString(totalSeconds: -5), "00:00")
    }
}

final class FocusModuleTests: XCTestCase {
    func testStartStopLifecycle() {
        let calendar = MockFocusCalendar()
        let module = FocusModule(calendarProbe: calendar, calendarPollInterval: 10_000)
        module.start()
        module.start()
        module.stop()
        module.stop()
        XCTAssertTrue(module.isEnabled)
    }

    func testStartPauseResetFlow() {
        let module = FocusModule(
            selectedPreset: FocusTimerPreset(id: "t", title: "Test", durationSeconds: 10),
            calendarProbe: MockFocusCalendar(),
            calendarPollInterval: 10_000
        )
        XCTAssertEqual(module.remainingSeconds, 10)
        module.startTimer()
        XCTAssertEqual(module.phase, .running)
        module.pauseTimer()
        XCTAssertEqual(module.phase, .paused)
        module.startTimer()
        XCTAssertEqual(module.phase, .running)
        module.resetTimer()
        XCTAssertEqual(module.phase, .idle)
        XCTAssertEqual(module.remainingSeconds, 10)
    }

    func testCountdownReachesZero() {
        let module = FocusModule(
            selectedPreset: FocusTimerPreset(id: "t", title: "Test", durationSeconds: 3),
            calendarProbe: MockFocusCalendar(),
            calendarPollInterval: 10_000
        )
        module.startTimer()
        module.advanceOneSecondForTesting()
        module.advanceOneSecondForTesting()
        module.advanceOneSecondForTesting()
        XCTAssertEqual(module.remainingSeconds, 0)
        XCTAssertEqual(module.phase, .idle)
    }

    func testPresetChangeWhileIdleResetsRemaining() {
        let module = FocusModule(calendarProbe: MockFocusCalendar(), calendarPollInterval: 10_000)
        XCTAssertEqual(module.remainingSeconds, FocusTimerPreset.defaultPreset.durationSeconds)
        module.selectPreset(.catalog[1])
        XCTAssertEqual(module.remainingSeconds, 5 * 60)
    }

    func testPresetChangeWhileRunningKeepsRemaining() {
        let module = FocusModule(
            selectedPreset: FocusTimerPreset(id: "t", title: "Test", durationSeconds: 30),
            calendarProbe: MockFocusCalendar(),
            calendarPollInterval: 10_000
        )
        module.startTimer()
        module.advanceOneSecondForTesting()
        XCTAssertEqual(module.remainingSeconds, 29)
        module.selectPreset(.catalog[1])
        XCTAssertEqual(module.remainingSeconds, 29)
    }

    func testCalendarDeniedDoesNotCrash() {
        let calendar = MockFocusCalendar()
        calendar.accessDenied = true
        let module = FocusModule(calendarProbe: calendar, calendarPollInterval: 10_000)
        let done = expectation(description: "calendar refresh")
        module.refreshCalendar()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            XCTAssertTrue(module.calendarAccessDenied)
            XCTAssertTrue(module.nextEvent.isEmpty)
            done.fulfill()
        }
        wait(for: [done], timeout: 2)
    }

    func testCalendarShowsNextEvent() {
        let calendar = MockFocusCalendar()
        let start = Date().addingTimeInterval(3_600)
        calendar.nextEvent = NextCalendarEvent(title: "Stand-up", startDate: start)
        let module = FocusModule(calendarProbe: calendar, calendarPollInterval: 10_000)
        let done = expectation(description: "event published")
        module.refreshCalendar()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            XCTAssertEqual(module.nextEvent.title, "Stand-up")
            XCTAssertFalse(module.calendarAccessDenied)
            done.fulfill()
        }
        wait(for: [done], timeout: 2)
    }

    func testConformsToModuleContract() {
        let module = FocusModule()
        XCTAssertEqual(module.id, "focus")
        XCTAssertEqual(module.title, "Focus")
        _ = module.compactContent()
        _ = module.expandedContent()
        _ = module.settingsContent()
    }
}