import SwiftUI
import XCTest
@testable import MorganizerLib

private final class MockWindowUndoSystem: WindowUndoSystemBridging {
    var trusted = false
    private(set) var openedSettings = false
    private(set) var startCount = 0
    private(set) var stopCount = 0
    private(set) var reopened: [ClosedWindowEntry] = []
    var reopenResult = true
    private var handler: ((WindowUndoCapture) -> Void)?

    var isAccessibilityTrusted: Bool { trusted }

    func openAccessibilitySettings() {
        openedSettings = true
    }

    func startMonitoring(onEvent: @escaping (WindowUndoCapture) -> Void) {
        startCount += 1
        handler = onEvent
    }

    func stopMonitoring() {
        stopCount += 1
        handler = nil
    }

    func reopen(_ entry: ClosedWindowEntry) -> Bool {
        reopened.append(entry)
        return reopenResult
    }

    func emit(_ capture: WindowUndoCapture) {
        handler?(capture)
    }
}

private final class MockWindowUndoHotkey: WindowUndoHotkeyRegistering {
    var onPressed: (() -> Void)?
    private(set) var registerCount = 0
    private(set) var unregisterCount = 0

    func register() {
        registerCount += 1
    }

    func unregister() {
        unregisterCount += 1
    }

    func press() {
        onPressed?()
    }
}

final class WindowUndoFormattingTests: XCTestCase {
    func testParsesFileURLAndPOSIXPath() {
        XCTAssertEqual(
            WindowUndoDocumentURL.parse("file:///tmp/Notes.txt")?.path,
            "/tmp/Notes.txt"
        )
        XCTAssertEqual(
            WindowUndoDocumentURL.parse("/Users/demo/Report.pdf")?.path,
            "/Users/demo/Report.pdf"
        )
        XCTAssertNil(WindowUndoDocumentURL.parse("   "))
        XCTAssertNil(WindowUndoDocumentURL.parse(nil))
    }

    func testRelativeTimestampIsNonEmpty() {
        let now = Date()
        let text = WindowUndoFormatting.relativeTimestamp(from: now.addingTimeInterval(-120), now: now)
        XCTAssertFalse(text.isEmpty)
    }
}

final class WindowUndoModuleTests: XCTestCase {
    func testStartStopLifecycleDoesNotNeedAccessibility() {
        let system = MockWindowUndoSystem()
        let hotkey = MockWindowUndoHotkey()
        let module = WindowUndoModule(system: system, hotkey: hotkey)

        module.start()
        module.start()
        XCTAssertEqual(system.startCount, 1)
        XCTAssertEqual(hotkey.registerCount, 1)
        XCTAssertFalse(module.isAccessibilityTrusted)

        module.stop()
        module.stop()
        XCTAssertEqual(system.stopCount, 2)
        XCTAssertEqual(hotkey.unregisterCount, 2)
        XCTAssertTrue(module.isEnabled)
    }

    func testRecordsClosedWindowsWithTitleAndDocument() {
        let system = MockWindowUndoSystem()
        system.trusted = true
        let module = WindowUndoModule(system: system, hotkey: MockWindowUndoHotkey())
        module.start()

        system.emit(
            WindowUndoCapture(
                appName: "Editor",
                bundleIdentifier: "se.golife.editor",
                windowTitle: "Draft",
                documentPath: "/tmp/Draft.txt",
                kind: .window
            )
        )

        XCTAssertEqual(module.entries.count, 1)
        XCTAssertEqual(module.entries.first?.appName, "Editor")
        XCTAssertEqual(module.entries.first?.windowTitle, "Draft")
        XCTAssertEqual(module.entries.first?.documentURL?.path, "/tmp/Draft.txt")
        XCTAssertEqual(module.entries.first?.bundleIdentifier, "se.golife.editor")
        module.stop()
    }

    func testDedupesConsecutiveIdenticalClosesAndBoundsHistory() {
        let system = MockWindowUndoSystem()
        let module = WindowUndoModule(system: system, hotkey: MockWindowUndoHotkey(), historyLimit: 20)
        module.start()

        let capture = WindowUndoCapture(
            appName: "Browser",
            bundleIdentifier: "se.golife.browser",
            windowTitle: "Inbox",
            kind: .window
        )
        system.emit(capture)
        system.emit(capture)
        XCTAssertEqual(module.entries.count, 1)

        for index in 0 ..< 25 {
            system.emit(
                WindowUndoCapture(
                    appName: "Browser",
                    bundleIdentifier: "se.golife.browser",
                    windowTitle: "Tab \(index)",
                    kind: .window
                )
            )
        }
        XCTAssertEqual(module.entries.count, 20)
        XCTAssertEqual(module.entries.first?.windowTitle, "Tab 24")
        XCTAssertEqual(module.entries.last?.windowTitle, "Tab 5")
        module.stop()
    }

    func testCoalescesAppQuitAfterRecentWindowClose() {
        var now = Date()
        let system = MockWindowUndoSystem()
        let module = WindowUndoModule(
            system: system,
            hotkey: MockWindowUndoHotkey(),
            clock: { now }
        )
        module.start()

        system.emit(
            WindowUndoCapture(
                appName: "Notes",
                bundleIdentifier: "se.golife.notesapp",
                windowTitle: "Scratch",
                kind: .window
            )
        )
        system.emit(
            WindowUndoCapture(
                appName: "Notes",
                bundleIdentifier: "se.golife.notesapp",
                windowTitle: "",
                kind: .application
            )
        )
        XCTAssertEqual(module.entries.map(\.kind), [.window])

        now = now.addingTimeInterval(2)
        system.emit(
            WindowUndoCapture(
                appName: "Notes",
                bundleIdentifier: "se.golife.notesapp",
                windowTitle: "",
                kind: .application
            )
        )
        XCTAssertEqual(module.entries.map(\.kind), [.application, .window])
        module.stop()
    }

    func testReopenLastClickedRemoveAndClear() throws {
        let system = MockWindowUndoSystem()
        let hotkey = MockWindowUndoHotkey()
        let module = WindowUndoModule(system: system, hotkey: hotkey)
        module.start()

        system.emit(
            WindowUndoCapture(
                appName: "Mail",
                bundleIdentifier: "se.golife.mail",
                windowTitle: "Inbox",
                kind: .window
            )
        )
        system.emit(
            WindowUndoCapture(
                appName: "Calendar",
                bundleIdentifier: "se.golife.calendar",
                windowTitle: "Week",
                documentPath: "/tmp/Week.ics",
                kind: .window
            )
        )

        module.reopenLast()
        XCTAssertEqual(system.reopened.last?.appName, "Calendar")
        XCTAssertEqual(system.reopened.last?.documentURL?.path, "/tmp/Week.ics")
        XCTAssertEqual(module.entries.map(\.appName), ["Mail"])

        let mailID = try XCTUnwrap(module.entries.first?.id)
        module.reopen(id: mailID)
        XCTAssertEqual(system.reopened.last?.windowTitle, "Inbox")
        XCTAssertTrue(module.entries.isEmpty)

        system.emit(
            WindowUndoCapture(
                appName: "Mail",
                bundleIdentifier: "se.golife.mail",
                windowTitle: "Inbox",
                kind: .window
            )
        )
        let remainingID = try XCTUnwrap(module.entries.first?.id)
        module.removeEntry(id: remainingID)
        XCTAssertTrue(module.entries.isEmpty)

        system.emit(
            WindowUndoCapture(
                appName: "Mail",
                bundleIdentifier: "se.golife.mail",
                windowTitle: "Sent",
                kind: .window
            )
        )
        module.clearHistory()
        XCTAssertTrue(module.entries.isEmpty)
        module.stop()
    }

    func testHotkeyReopensLastEntry() {
        let system = MockWindowUndoSystem()
        let hotkey = MockWindowUndoHotkey()
        let module = WindowUndoModule(system: system, hotkey: hotkey)
        module.start()
        system.emit(
            WindowUndoCapture(
                appName: "Preview",
                bundleIdentifier: "se.golife.preview",
                windowTitle: "Photo",
                kind: .window
            )
        )

        hotkey.press()
        XCTAssertEqual(system.reopened.count, 1)
        XCTAssertEqual(system.reopened.first?.windowTitle, "Photo")
        XCTAssertTrue(module.entries.isEmpty)
        module.stop()
    }

    func testFailedReopenKeepsHistory() {
        let system = MockWindowUndoSystem()
        system.reopenResult = false
        let module = WindowUndoModule(system: system, hotkey: MockWindowUndoHotkey())
        module.start()
        system.emit(
            WindowUndoCapture(
                appName: "Preview",
                bundleIdentifier: "se.golife.preview",
                windowTitle: "Photo",
                kind: .window
            )
        )
        module.reopenLast()
        XCTAssertEqual(module.entries.count, 1)
        module.stop()
    }

    func testPermissionBannerActionsStayOnMock() {
        let system = MockWindowUndoSystem()
        system.trusted = false
        let module = WindowUndoModule(system: system, hotkey: MockWindowUndoHotkey())
        module.refreshAccessibilityStatus()
        XCTAssertFalse(module.isAccessibilityTrusted)

        module.openAccessibilitySettings()
        XCTAssertTrue(system.openedSettings)

        system.trusted = true
        module.refreshAccessibilityStatus()
        XCTAssertTrue(module.isAccessibilityTrusted)
    }

    func testConformsToModuleContract() {
        let module = WindowUndoModule(system: MockWindowUndoSystem(), hotkey: MockWindowUndoHotkey())
        XCTAssertEqual(module.id, "window-undo")
        XCTAssertEqual(module.title, "Undo")
        XCTAssertEqual(module.systemImage, "macwindow")
        _ = module.compactContent()
        _ = module.expandedContent()
        _ = module.settingsContent()
    }
}
