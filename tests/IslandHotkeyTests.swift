import Carbon
import XCTest
@testable import MorganizerLib

final class IslandHotkeyTests: XCTestCase {
    private let storageKey = "se.golife.morganizer.islandToggleShortcut"
    private let original = MorganizerReservedShortcut.toggleIsland
    private let custom = KeyboardShortcut(keyCode: UInt32(kVK_ANSI_J), modifiers: UInt32(controlKey))
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var settings: SettingsStore!
    private var hotkey: IslandHotkeyStub!
    private var controller: IslandHotkeyController!

    override func setUp() {
        super.setUp()
        suiteName = "morganizer.island-hotkey.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        settings = SettingsStore(defaults: defaults)
        hotkey = IslandHotkeyStub()
        controller = IslandHotkeyController(settings: settings, hotkey: hotkey)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    func testDefaultsToOptionSpace() {
        XCTAssertEqual(settings.islandToggleShortcut.keyCode, 49)
        XCTAssertEqual(settings.islandToggleShortcut.modifiers, UInt32(optionKey))
        XCTAssertEqual(settings.islandToggleShortcut.displayString, "⌥Space")
        XCTAssertNil(defaults.object(forKey: storageKey))
    }

    func testPersistsShortcutAsJSONDataAndRegistersItOnLaunch() throws {
        XCTAssertNil(controller.apply(custom))
        let data = try XCTUnwrap(defaults.data(forKey: storageKey))
        XCTAssertEqual(try JSONDecoder().decode(KeyboardShortcut.self, from: data), custom)

        let reloaded = SettingsStore(defaults: defaults)
        let launchHotkey = IslandHotkeyStub()
        IslandHotkeyController(settings: reloaded, hotkey: launchHotkey).start()
        XCTAssertEqual(reloaded.islandToggleShortcut, custom)
        XCTAssertEqual(launchHotkey.registered, custom)
    }

    func testUnreadableStoredValuesFallBackToDefault() {
        defaults.set("not data", forKey: storageKey)
        XCTAssertEqual(SettingsStore(defaults: defaults).islandToggleShortcut, original)
        defaults.set(Data("not JSON".utf8), forKey: storageKey)
        XCTAssertEqual(SettingsStore(defaults: defaults).islandToggleShortcut, original)
    }

    func testInvalidAndReservedStoredValuesFallBackToDefault() throws {
        let invalid = [
            KeyboardShortcut(keyCode: custom.keyCode, modifiers: UInt32(shiftKey)),
            KeyboardShortcut(keyCode: KeyboardShortcut.escapeKeyCode, modifiers: custom.modifiers),
            KeyboardShortcut(keyCode: 128, modifiers: custom.modifiers),
            MorganizerReservedShortcut.clipboardHistory,
            MorganizerReservedShortcut.windowUndo
        ]
        for shortcut in invalid {
            defaults.set(try JSONEncoder().encode(shortcut), forKey: storageKey)
            XCTAssertEqual(SettingsStore(defaults: defaults).islandToggleShortcut, original)
        }
    }

    func testRejectsInvalidAndReservedShortcutsWithoutSavingOrRegistering() {
        controller.start()
        let shiftOnly = KeyboardShortcut(keyCode: custom.keyCode, modifiers: UInt32(shiftKey))
        let invalidKey = KeyboardShortcut(keyCode: KeyboardShortcut.escapeKeyCode, modifiers: custom.modifiers)
        XCTAssertEqual(controller.apply(shiftOnly), "Use Control, Option, or Command.")
        XCTAssertEqual(controller.apply(invalidKey), "Use Control, Option, or Command.")
        XCTAssertEqual(
            controller.apply(MorganizerReservedShortcut.clipboardHistory),
            "Already used by Clipboard History."
        )
        XCTAssertEqual(controller.apply(MorganizerReservedShortcut.windowUndo), "Already used by Window Undo.")
        XCTAssertEqual(hotkey.attempts, [original])
        XCTAssertEqual(settings.islandToggleShortcut, original)
        XCTAssertNil(defaults.object(forKey: storageKey))
    }

    func testAppliesAndRegistersNewShortcutImmediately() {
        controller.start()
        XCTAssertNil(controller.apply(custom))
        XCTAssertEqual(hotkey.attempts, [original, custom])
        XCTAssertEqual(hotkey.registered, custom)
        XCTAssertEqual(settings.islandToggleShortcut, custom)
    }

    func testFailedRegistrationRestoresPreviousShortcutWithoutSaving() {
        controller.start()
        hotkey.failNextRegistration = true
        XCTAssertEqual(
            controller.apply(custom),
            "Could not register this shortcut. It may already be in use."
        )
        XCTAssertEqual(hotkey.attempts, [original, custom, original])
        XCTAssertEqual(hotkey.registered, original)
        XCTAssertEqual(settings.islandToggleShortcut, original)
        XCTAssertNil(defaults.object(forKey: storageKey))
    }

    func testRecordingPausesAndResumesTheShortcut() {
        controller.start()
        controller.beginRecording()
        XCTAssertNil(hotkey.registered)
        XCTAssertNil(controller.apply(original))
        XCTAssertEqual(hotkey.attempts, [original])

        controller.endRecording()
        XCTAssertEqual(hotkey.attempts, [original, original])
        XCTAssertEqual(hotkey.registered, original)
        controller.stop()
        XCTAssertNil(hotkey.registered)
    }

    func testUnchangedShortcutRetriesRegistrationIfNeededWithoutSaving() {
        hotkey.failNextRegistration = true
        controller.start()
        XCTAssertNil(hotkey.registered)

        XCTAssertNil(controller.apply(original))
        XCTAssertEqual(hotkey.attempts, [original, original])
        XCTAssertEqual(hotkey.registered, original)
        XCTAssertNil(defaults.object(forKey: storageKey))
    }

    func testReapplyingCurrentShortcutReportsRegistrationFailure() {
        controller.start()
        hotkey.failNextRegistration = true

        XCTAssertEqual(
            controller.apply(original),
            "Could not register this shortcut. It may already be in use."
        )
        XCTAssertEqual(hotkey.attempts, [original, original])
        XCTAssertNil(hotkey.registered)
        XCTAssertEqual(settings.islandToggleShortcut, original)
        XCTAssertNil(defaults.object(forKey: storageKey))
    }

    func testResetRollsBackOnFailureAndPersistsDefaultOnSuccess() {
        XCTAssertNil(controller.apply(custom))
        hotkey.failNextRegistration = true
        XCTAssertEqual(
            controller.resetToDefault(),
            "Could not register this shortcut. It may already be in use."
        )
        XCTAssertEqual(hotkey.registered, custom)
        XCTAssertEqual(SettingsStore(defaults: defaults).islandToggleShortcut, custom)

        XCTAssertNil(controller.resetToDefault())
        XCTAssertEqual(hotkey.attempts, [custom, original, custom, original])
        XCTAssertEqual(hotkey.registered, original)
        XCTAssertEqual(settings.islandToggleShortcut, original)
        XCTAssertEqual(SettingsStore(defaults: defaults).islandToggleShortcut, original)
    }
}

private final class IslandHotkeyStub: GlobalHotkeyRegistering {
    var onPressed: (() -> Void)?
    var failNextRegistration = false
    private(set) var attempts: [KeyboardShortcut] = []
    private(set) var registered: KeyboardShortcut?

    func register(keyCode: UInt32, modifiers: UInt32) -> Bool {
        let shortcut = KeyboardShortcut(keyCode: keyCode, modifiers: modifiers)
        attempts.append(shortcut)
        if failNextRegistration {
            failNextRegistration = false
            registered = nil
            return false
        }
        registered = shortcut
        return true
    }

    func unregister() {
        registered = nil
    }
}
