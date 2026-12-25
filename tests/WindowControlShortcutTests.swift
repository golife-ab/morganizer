import AppKit
import Carbon
import CoreGraphics
import XCTest
@testable import MorganizerLib

final class WindowControlShortcutTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var store: WindowControlShortcutStore!

    override func setUp() {
        suiteName = "morganizer.window-control.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        store = WindowControlShortcutStore(defaults: defaults)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        suiteName = nil
        defaults = nil
        store = nil
    }

    func testDefaultShortcutsMatchOriginalBindings() {
        let defaults = WindowControlShortcutSet.defaults
        XCTAssertEqual(defaults.moveToNextDisplay.keyCode, UInt32(kVK_ANSI_M))
        XCTAssertEqual(defaults.forceSixteenNine.keyCode, UInt32(kVK_ANSI_F))
        XCTAssertEqual(defaults.center.keyCode, UInt32(kVK_ANSI_C))
        let modifiers = UInt32(controlKey | optionKey)
        XCTAssertEqual(defaults.moveToNextDisplay.modifiers, modifiers)
        XCTAssertEqual(defaults.forceSixteenNine.modifiers, modifiers)
        XCTAssertEqual(defaults.center.modifiers, modifiers)
        XCTAssertEqual(defaults.moveToNextDisplay.displayString, "⌃⌥M")
        XCTAssertEqual(defaults.forceSixteenNine.displayString, "⌃⌥F")
        XCTAssertEqual(defaults.center.displayString, "⌃⌥C")
    }

    func testShortcutRoundTripSerialization() throws {
        let original = KeyboardShortcut(
            keyCode: UInt32(kVK_ANSI_M),
            modifiers: UInt32(controlKey | optionKey | shiftKey)
        )
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(KeyboardShortcut.self, from: data)
        XCTAssertEqual(decoded, original)
        XCTAssertEqual(decoded.keyCode, UInt32(kVK_ANSI_M))
        XCTAssertEqual(decoded.modifiers, UInt32(controlKey | optionKey | shiftKey))
    }

    func testShortcutSetRoundTripSerialization() throws {
        var original = WindowControlShortcutSet.defaults
        original.center = KeyboardShortcut(
            keyCode: UInt32(kVK_ANSI_J),
            modifiers: UInt32(cmdKey | optionKey)
        )
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(WindowControlShortcutSet.self, from: data)
        XCTAssertEqual(decoded, original)
    }

    func testMissingStoredDataFallsBackToDefaults() {
        XCTAssertNil(defaults.data(forKey: WindowControlShortcutStore.defaultsKey))
        XCTAssertEqual(store.load(), .defaults)
    }

    func testPersistsAndReloadsCustomShortcuts() {
        var custom = WindowControlShortcutSet.defaults
        custom.moveToNextDisplay = KeyboardShortcut(
            keyCode: UInt32(kVK_ANSI_N),
            modifiers: UInt32(controlKey | cmdKey)
        )
        store.save(custom)

        XCTAssertEqual(
            defaults.data(forKey: "se.golife.morganizer.module.window-control.shortcuts") != nil,
            true
        )
        let reloaded = WindowControlShortcutStore(defaults: defaults).load()
        XCTAssertEqual(reloaded, custom)
        XCTAssertEqual(reloaded.moveToNextDisplay.displayString, "⌃⌘N")
    }

    func testInvalidStoredJSONFallsBackToDefaults() {
        defaults.set(Data("not-json".utf8), forKey: WindowControlShortcutStore.defaultsKey)
        XCTAssertEqual(store.load(), .defaults)
    }

    func testInvalidStoredShortcutFallsBackToDefaults() throws {
        var invalid = WindowControlShortcutSet.defaults
        invalid.center = KeyboardShortcut(keyCode: UInt32(kVK_ANSI_C), modifiers: 0)
        let data = try JSONEncoder().encode(invalid)
        defaults.set(data, forKey: WindowControlShortcutStore.defaultsKey)
        XCTAssertEqual(store.load().center, WindowControlShortcutSet.defaults.center)
        XCTAssertEqual(store.load().moveToNextDisplay, WindowControlShortcutSet.defaults.moveToNextDisplay)
    }

    func testShiftOnlyStoredShortcutFallsBackToDefault() throws {
        var invalid = WindowControlShortcutSet.defaults
        invalid.forceSixteenNine = KeyboardShortcut(
            keyCode: UInt32(kVK_ANSI_F),
            modifiers: UInt32(shiftKey)
        )
        defaults.set(try JSONEncoder().encode(invalid), forKey: WindowControlShortcutStore.defaultsKey)
        XCTAssertEqual(store.load(), .defaults)
    }

    func testConflictingStoredShortcutsFallBackToDefaults() throws {
        var conflicting = WindowControlShortcutSet.defaults
        conflicting.center = conflicting.moveToNextDisplay
        defaults.set(try JSONEncoder().encode(conflicting), forKey: WindowControlShortcutStore.defaultsKey)
        XCTAssertEqual(store.load(), .defaults)
    }

    func testReservedStoredShortcutFallsBackToDefaults() throws {
        var reserved = WindowControlShortcutSet.defaults
        reserved.moveToNextDisplay = MorganizerReservedShortcut.windowUndo
        defaults.set(try JSONEncoder().encode(reserved), forKey: WindowControlShortcutStore.defaultsKey)
        XCTAssertEqual(store.load(), .defaults)
    }

    func testRejectsDuplicateWindowControlShortcut() {
        let message = WindowControlShortcutConflict.message(
            for: WindowControlShortcutSet.defaults.forceSixteenNine,
            assigning: .moveToNextDisplay,
            in: .defaults
        )
        XCTAssertEqual(message, "Already used by Resize to 16:9.")
    }

    func testRejectsWindowUndoClipboardAndIslandCollisions() {
        XCTAssertEqual(
            WindowControlShortcutConflict.message(
                for: MorganizerReservedShortcut.windowUndo,
                assigning: .center,
                in: .defaults
            ),
            "Already used by Window Undo."
        )
        XCTAssertEqual(
            WindowControlShortcutConflict.message(
                for: MorganizerReservedShortcut.clipboardHistory,
                assigning: .center,
                in: .defaults
            ),
            "Already used by Clipboard History."
        )
        XCTAssertEqual(
            WindowControlShortcutConflict.message(
                for: MorganizerReservedShortcut.toggleIsland,
                assigning: .center,
                in: .defaults
            ),
            "Already used by the island."
        )
    }

    func testRejectsShortcutWithoutRequiredModifier() {
        let plain = KeyboardShortcut(keyCode: UInt32(kVK_ANSI_M), modifiers: 0)
        XCTAssertEqual(
            WindowControlShortcutConflict.message(
                for: plain,
                assigning: .moveToNextDisplay,
                in: .defaults
            ),
            "Use Control, Option, or Command."
        )
        XCTAssertFalse(plain.isValid)
        XCTAssertTrue(
            KeyboardShortcut(
                keyCode: UInt32(kVK_ANSI_M),
                modifiers: UInt32(optionKey)
            ).isValid
        )
    }

    func testResetToDefaultsRestoresOriginalBindings() {
        var custom = WindowControlShortcutSet.defaults
        custom.center = KeyboardShortcut(
            keyCode: UInt32(kVK_ANSI_K),
            modifiers: UInt32(controlKey | optionKey)
        )
        store.save(custom)
        XCTAssertNotEqual(store.load(), .defaults)

        store.reset()
        XCTAssertEqual(store.load(), .defaults)
        XCTAssertEqual(
            WindowControlShortcutStore(defaults: defaults).load(),
            .defaults
        )
    }

    func testModuleLoadsPersistedShortcutsAndReregistersOnChange() {
        var custom = WindowControlShortcutSet.defaults
        custom.moveToNextDisplay = KeyboardShortcut(
            keyCode: UInt32(kVK_ANSI_N),
            modifiers: UInt32(controlKey | optionKey)
        )
        store.save(custom)

        let hotkey = RecordingHotkey()
        let module = WindowControlModule(
            system: InactiveWindowControlSystem(),
            hotkey: hotkey,
            defaults: defaults
        )
        XCTAssertEqual(module.shortcuts, custom)

        module.start()
        XCTAssertEqual(hotkey.lastRegistered, custom)

        let replacement = KeyboardShortcut(
            keyCode: UInt32(kVK_ANSI_P),
            modifiers: UInt32(cmdKey | optionKey)
        )
        XCTAssertNil(module.applyShortcut(replacement, for: .center))
        XCTAssertEqual(module.shortcuts.center, replacement)
        XCTAssertEqual(hotkey.lastRegistered?.center, replacement)
        XCTAssertEqual(hotkey.registerCount, 2)
        XCTAssertEqual(store.load().center, replacement)

        module.resetShortcutsToDefaults()
        XCTAssertEqual(module.shortcuts, .defaults)
        XCTAssertEqual(store.load(), .defaults)
        XCTAssertEqual(hotkey.lastRegistered, .defaults)
        module.stop()
    }

    func testModuleRejectsConflictsWithoutSaving() {
        let hotkey = RecordingHotkey()
        let module = WindowControlModule(
            system: InactiveWindowControlSystem(),
            hotkey: hotkey,
            defaults: defaults
        )
        module.start()
        let before = hotkey.registerCount

        XCTAssertEqual(
            module.applyShortcut(MorganizerReservedShortcut.windowUndo, for: .center),
            "Already used by Window Undo."
        )
        XCTAssertEqual(
            module.applyShortcut(module.shortcuts.forceSixteenNine, for: .moveToNextDisplay),
            "Already used by Resize to 16:9."
        )
        XCTAssertEqual(module.shortcuts, .defaults)
        XCTAssertEqual(store.load(), .defaults)
        XCTAssertEqual(hotkey.registerCount, before)
        module.stop()
    }

    func testFailedRegistrationKeepsPreviousShortcut() {
        let hotkey = RecordingHotkey()
        let module = WindowControlModule(
            system: InactiveWindowControlSystem(),
            hotkey: hotkey,
            defaults: defaults
        )
        module.start()

        let replacement = KeyboardShortcut(
            keyCode: UInt32(kVK_ANSI_P),
            modifiers: UInt32(controlKey | optionKey)
        )
        hotkey.failNextActions = [.center]
        XCTAssertEqual(
            module.applyShortcut(replacement, for: .center),
            "Could not register this shortcut. It may already be in use."
        )
        XCTAssertEqual(module.shortcuts, .defaults)
        XCTAssertEqual(store.load(), .defaults)
        XCTAssertEqual(hotkey.lastRegistered, .defaults)
        module.stop()
    }

    func testDisabledModulePersistsShortcutsWithoutRegistering() {
        let hotkey = RecordingHotkey()
        let module = WindowControlModule(
            system: InactiveWindowControlSystem(),
            hotkey: hotkey,
            defaults: defaults
        )
        let replacement = KeyboardShortcut(
            keyCode: UInt32(kVK_ANSI_P),
            modifiers: UInt32(controlKey | optionKey)
        )
        XCTAssertNil(module.applyShortcut(replacement, for: .center))
        XCTAssertEqual(store.load().center, replacement)
        XCTAssertEqual(hotkey.registerCount, 0)

        module.start()
        XCTAssertEqual(hotkey.lastRegistered?.center, replacement)
        module.stop()
        XCTAssertEqual(hotkey.unregisterCount, 1)
    }

    func testCocoaModifierConversionUsesCarbonFlags() {
        let flags: NSEvent.ModifierFlags = [.control, .option, .shift, .command]
        XCTAssertEqual(
            KeyboardShortcut.carbonModifiers(from: flags),
            UInt32(controlKey | optionKey | shiftKey | cmdKey)
        )
        let shortcut = KeyboardShortcut(keyCode: UInt16(kVK_ANSI_M), cocoaModifiers: [.control, .option])
        XCTAssertEqual(shortcut, WindowControlShortcutSet.defaults.moveToNextDisplay)
    }

    func testCompactLabelUsesConfiguredShortcuts() {
        var custom = WindowControlShortcutSet.defaults
        custom.center = KeyboardShortcut(
            keyCode: UInt32(kVK_Space),
            modifiers: UInt32(controlKey | optionKey)
        )
        XCTAssertEqual(custom.compactLabel, "⌃⌥M  ⌃⌥F  ⌃⌥Space")
    }
}

private final class RecordingHotkey: WindowControlHotkeyRegistering {
    var onAction: ((WindowControlAction) -> Void)?
    var failNextActions: Set<WindowControlAction> = []
    private(set) var registerCount = 0
    private(set) var unregisterCount = 0
    private(set) var lastRegistered: WindowControlShortcutSet?

    @discardableResult
    func register(_ shortcuts: WindowControlShortcutSet) -> Set<WindowControlAction> {
        registerCount += 1
        lastRegistered = shortcuts
        if !failNextActions.isEmpty {
            let failed = failNextActions
            failNextActions = []
            return failed
        }
        return []
    }

    func unregister() {
        unregisterCount += 1
    }
}

private final class InactiveWindowControlSystem: WindowControlSystemBridging {
    var isAccessibilityTrusted: Bool { false }
    func openAccessibilitySettings() {}
    func currentLayout() -> WindowControlScreenLayout {
        WindowControlScreenLayout(screens: [], primaryMaxY: 0)
    }
    func focusedWindowFrameAX() -> CGRect? { nil }
    func setFocusedWindowFrameAX(_ frame: CGRect) -> Bool { false }
}
