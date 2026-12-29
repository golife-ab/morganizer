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
        XCTAssertEqual(defaults.moveToNextDisplay?.keyCode, UInt32(kVK_ANSI_M))
        XCTAssertEqual(defaults.forceSixteenNine?.keyCode, UInt32(kVK_ANSI_F))
        XCTAssertEqual(defaults.center?.keyCode, UInt32(kVK_ANSI_C))
        XCTAssertEqual(defaults.snapLeftHalf?.keyCode, UInt32(kVK_LeftArrow))
        XCTAssertEqual(defaults.snapRightHalf?.keyCode, UInt32(kVK_RightArrow))
        XCTAssertEqual(defaults.enterFullScreen?.keyCode, UInt32(kVK_UpArrow))
        XCTAssertEqual(defaults.restorePreviousFrame?.keyCode, UInt32(kVK_DownArrow))
        XCTAssertNil(defaults.snapTopLeftQuarter)
        XCTAssertNil(defaults.snapTopRightQuarter)
        XCTAssertNil(defaults.snapBottomLeftQuarter)
        XCTAssertNil(defaults.snapBottomRightQuarter)
        let modifiers = UInt32(controlKey | optionKey)
        XCTAssertEqual(defaults.moveToNextDisplay?.modifiers, modifiers)
        XCTAssertEqual(defaults.forceSixteenNine?.modifiers, modifiers)
        XCTAssertEqual(defaults.center?.modifiers, modifiers)
        XCTAssertEqual(defaults.snapLeftHalf?.modifiers, modifiers)
        XCTAssertEqual(defaults.snapRightHalf?.modifiers, modifiers)
        XCTAssertEqual(defaults.enterFullScreen?.modifiers, modifiers)
        XCTAssertEqual(defaults.restorePreviousFrame?.modifiers, modifiers)
        XCTAssertEqual(defaults.moveToNextDisplay?.displayString, "⌃⌥M")
        XCTAssertEqual(defaults.forceSixteenNine?.displayString, "⌃⌥F")
        XCTAssertEqual(defaults.center?.displayString, "⌃⌥C")
        XCTAssertEqual(defaults.snapLeftHalf?.displayString, "⌃⌥←")
        XCTAssertEqual(defaults.snapRightHalf?.displayString, "⌃⌥→")
        XCTAssertEqual(defaults.enterFullScreen?.displayString, "⌃⌥↑")
        XCTAssertEqual(defaults.restorePreviousFrame?.displayString, "⌃⌥↓")
        XCTAssertTrue(defaults.snapLeftHalfEnabled)
        XCTAssertTrue(defaults.restorePreviousFrameEnabled)
        XCTAssertTrue(defaults.snapTopRightQuarterEnabled)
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
        XCTAssertEqual(reloaded.moveToNextDisplay?.displayString, "⌃⌘N")
    }

    func testReloadRepairsCustomIslandConflictAndPreservesOtherCustomBindings() {
        let island = KeyboardShortcut(keyCode: UInt32(kVK_ANSI_J), modifiers: UInt32(optionKey))
        var saved = WindowControlShortcutSet.defaults
        saved.center = island
        saved.moveToNextDisplay = KeyboardShortcut(keyCode: UInt32(kVK_ANSI_K), modifiers: UInt32(optionKey))
        saved.snapLeftHalf = KeyboardShortcut(keyCode: UInt32(kVK_ANSI_L), modifiers: UInt32(optionKey))
        store.save(saved)
        SettingsStore(defaults: defaults).islandToggleShortcut = island

        var expected = saved
        expected.center = WindowControlShortcutSet.defaults.center
        XCTAssertEqual(store.load(), expected)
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
            for: WindowControlShortcutSet.defaults.forceSixteenNine!,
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
                in: .defaults,
                islandToggleShortcut: MorganizerReservedShortcut.toggleIsland
            ),
            "Already used by the island."
        )
    }

    func testChangingIslandShortcutUpdatesWindowControlReservations() {
        let settings = SettingsStore(defaults: defaults)
        let module = WindowControlModule(
            system: InactiveWindowControlSystem(),
            hotkey: RecordingHotkey(),
            resizeTap: ShortcutTestResizeTap(),
            arrowTap: ShortcutTestArrowTap(),
            dragTap: ShortcutTestDragTap(),
            preview: ShortcutTestPreview(),
            defaults: defaults
        )
        let optionSpace = MorganizerReservedShortcut.toggleIsland
        let custom = KeyboardShortcut(keyCode: UInt32(kVK_ANSI_J), modifiers: UInt32(optionKey))
        XCTAssertEqual(module.applyShortcut(optionSpace, for: .center), "Already used by the island.")

        settings.islandToggleShortcut = custom
        XCTAssertEqual(module.applyShortcut(custom, for: .center), "Already used by the island.")
        XCTAssertNil(module.applyShortcut(optionSpace, for: .center))
        XCTAssertEqual(store.load().center, optionSpace)

        var storedConflict = WindowControlShortcutSet.defaults
        storedConflict.center = custom
        store.save(storedConflict)
        XCTAssertEqual(store.load(), .defaults)
    }

    func testIslandRejectsSavedWindowControlShortcutsBeforeAndAfterDisablingModule() {
        let settings = SettingsStore(defaults: defaults)
        let original = KeyboardShortcut(keyCode: UInt32(kVK_ANSI_J), modifiers: UInt32(optionKey))
        settings.islandToggleShortcut = original
        let optionSpace = MorganizerReservedShortcut.toggleIsland
        var saved = WindowControlShortcutSet.defaults
        saved.center = optionSpace
        store.save(saved)

        let module = WindowControlModule(
            system: InactiveWindowControlSystem(),
            hotkey: RecordingHotkey(),
            resizeTap: ShortcutTestResizeTap(),
            arrowTap: ShortcutTestArrowTap(),
            dragTap: ShortcutTestDragTap(),
            preview: ShortcutTestPreview(),
            defaults: defaults
        )
        let registry = ModuleRegistry(settings: settings)
        registry.register(module)
        registry.startAll()
        defer { registry.stopAll() }

        let hotkey = ShortcutTestIslandHotkey()
        let controller = IslandHotkeyController(
            settings: settings,
            hotkey: hotkey,
            extraConflictTitle: registry.shortcutConflictTitle(for:)
        )
        controller.start()

        XCTAssertTrue(module.isEnabled)
        XCTAssertEqual(controller.apply(saved.moveToNextDisplay!), "Already used by Move to Next Display.")
        XCTAssertEqual(controller.resetToDefault(), "Already used by Center Window.")

        settings.setModuleEnabled(id: module.id, enabled: false)
        XCTAssertFalse(module.isEnabled)
        XCTAssertEqual(controller.apply(saved.moveToNextDisplay!), "Already used by Move to Next Display.")
        XCTAssertEqual(controller.apply(optionSpace), "Already used by Center Window.")
        XCTAssertEqual(controller.resetToDefault(), "Already used by Center Window.")
        XCTAssertEqual(hotkey.attempts, [original])
        XCTAssertEqual(hotkey.unregisterCount, 0)
        XCTAssertEqual(settings.islandToggleShortcut, original)
        XCTAssertEqual(SettingsStore(defaults: defaults).islandToggleShortcut, original)
    }

    func testSanitizationPreservesCustomShortcutsWhenIslandUsesAWindowDefault() {
        let island = WindowControlShortcutSet.defaults.moveToNextDisplay!
        SettingsStore(defaults: defaults).islandToggleShortcut = island
        var saved = WindowControlShortcutSet.defaults
        saved.center = KeyboardShortcut(keyCode: UInt32(kVK_ANSI_J), modifiers: UInt32(optionKey))
        saved.forceSixteenNine = MorganizerReservedShortcut.windowUndo
        store.save(saved)

        var expected = saved
        expected.forceSixteenNine = WindowControlShortcutSet.defaults.forceSixteenNine
        XCTAssertEqual(saved.sanitized(islandToggleShortcut: island), expected)
        XCTAssertEqual(store.load(), expected)

        let hotkey = RecordingHotkey()
        let module = WindowControlModule(
            system: InactiveWindowControlSystem(),
            hotkey: hotkey,
            resizeTap: ShortcutTestResizeTap(),
            arrowTap: ShortcutTestArrowTap(),
            dragTap: ShortcutTestDragTap(),
            preview: ShortcutTestPreview(),
            defaults: defaults
        )
        module.start()
        defer { module.stop() }
        XCTAssertEqual(hotkey.lastRegistered, expected)
        XCTAssertEqual(hotkey.lastExcluded, [.moveToNextDisplay])
    }

    func testResetKeepsBindingWhoseDefaultIsUsedByIslandAndResetsOtherBindings() {
        SettingsStore(defaults: defaults).islandToggleShortcut = WindowControlShortcutSet.defaults.moveToNextDisplay!
        var saved = WindowControlShortcutSet.defaults
        saved.moveToNextDisplay = WindowControlShortcutSet.defaults.center
        saved.center = KeyboardShortcut(keyCode: UInt32(kVK_ANSI_J), modifiers: UInt32(optionKey))
        saved.forceSixteenNine = KeyboardShortcut(keyCode: UInt32(kVK_ANSI_K), modifiers: UInt32(optionKey))
        store.save(saved)

        let hotkey = RecordingHotkey()
        let module = WindowControlModule(
            system: InactiveWindowControlSystem(),
            hotkey: hotkey,
            resizeTap: ShortcutTestResizeTap(),
            arrowTap: ShortcutTestArrowTap(),
            dragTap: ShortcutTestDragTap(),
            preview: ShortcutTestPreview(),
            defaults: defaults
        )
        module.start()
        defer { module.stop() }

        XCTAssertEqual(module.resetShortcutsToDefaults(), [
            .moveToNextDisplay: "Could not reset to ⌃⌥M. Already used by the island.",
            .center: "Could not reset to ⌃⌥C. Already used by Move to Next Display."
        ])
        var expected = saved
        expected.forceSixteenNine = WindowControlShortcutSet.defaults.forceSixteenNine
        XCTAssertEqual(module.shortcuts, expected)
        XCTAssertEqual(store.load(), expected)
        XCTAssertEqual(hotkey.lastRegistered, expected)
        XCTAssertEqual(hotkey.lastExcluded, [])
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
            resizeTap: ShortcutTestResizeTap(),
            arrowTap: ShortcutTestArrowTap(),
            dragTap: ShortcutTestDragTap(),
            preview: ShortcutTestPreview(),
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
            resizeTap: ShortcutTestResizeTap(),
            arrowTap: ShortcutTestArrowTap(),
            dragTap: ShortcutTestDragTap(),
            preview: ShortcutTestPreview(),
            defaults: defaults
        )
        module.start()
        let before = hotkey.registerCount

        XCTAssertEqual(
            module.applyShortcut(MorganizerReservedShortcut.windowUndo, for: .center),
            "Already used by Window Undo."
        )
        XCTAssertEqual(
            module.applyShortcut(module.shortcuts.forceSixteenNine!, for: .moveToNextDisplay),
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
            resizeTap: ShortcutTestResizeTap(),
            arrowTap: ShortcutTestArrowTap(),
            dragTap: ShortcutTestDragTap(),
            preview: ShortcutTestPreview(),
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
            resizeTap: ShortcutTestResizeTap(),
            arrowTap: ShortcutTestArrowTap(),
            dragTap: ShortcutTestDragTap(),
            preview: ShortcutTestPreview(),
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
        XCTAssertEqual(custom.compactLabel, "⌃⌥M  ⌃⌥F  ⌃⌥Space  ⌃⌥←  ⌃⌥→  ⌃⌥↑  ⌃⌥↓")
    }

    func testLegacyStoredShortcutsGainHalfSnapDefaults() throws {
        struct LegacyShortcutSet: Encodable {
            var moveToNextDisplay: KeyboardShortcut
            var forceSixteenNine: KeyboardShortcut
            var center: KeyboardShortcut
        }
        let legacy = LegacyShortcutSet(
            moveToNextDisplay: WindowControlShortcutSet.defaults.moveToNextDisplay!,
            forceSixteenNine: WindowControlShortcutSet.defaults.forceSixteenNine!,
            center: KeyboardShortcut(
                keyCode: UInt32(kVK_ANSI_J),
                modifiers: UInt32(cmdKey | optionKey)
            )
        )
        defaults.set(try JSONEncoder().encode(legacy), forKey: WindowControlShortcutStore.defaultsKey)
        let loaded = store.load()
        XCTAssertEqual(loaded.center, legacy.center)
        XCTAssertEqual(loaded.snapLeftHalf, WindowControlShortcutSet.defaults.snapLeftHalf)
        XCTAssertEqual(loaded.snapRightHalf, WindowControlShortcutSet.defaults.snapRightHalf)
        XCTAssertEqual(loaded.enterFullScreen, WindowControlShortcutSet.defaults.enterFullScreen)
        XCTAssertEqual(loaded.restorePreviousFrame, WindowControlShortcutSet.defaults.restorePreviousFrame)
        XCTAssertEqual(loaded.moveToNextDisplay, WindowControlShortcutSet.defaults.moveToNextDisplay)
    }

    func testStoredHalfSnapShortcutsGainFillVisibleDefault() throws {
        struct HalfSnapShortcutSet: Encodable {
            var moveToNextDisplay: KeyboardShortcut
            var forceSixteenNine: KeyboardShortcut
            var center: KeyboardShortcut
            var snapLeftHalf: KeyboardShortcut
            var snapRightHalf: KeyboardShortcut
        }
        let stored = HalfSnapShortcutSet(
            moveToNextDisplay: WindowControlShortcutSet.defaults.moveToNextDisplay!,
            forceSixteenNine: WindowControlShortcutSet.defaults.forceSixteenNine!,
            center: WindowControlShortcutSet.defaults.center!,
            snapLeftHalf: KeyboardShortcut(
                keyCode: UInt32(kVK_ANSI_J),
                modifiers: UInt32(controlKey | optionKey)
            ),
            snapRightHalf: WindowControlShortcutSet.defaults.snapRightHalf!
        )
        defaults.set(try JSONEncoder().encode(stored), forKey: WindowControlShortcutStore.defaultsKey)
        let loaded = store.load()
        XCTAssertEqual(loaded.snapLeftHalf, stored.snapLeftHalf)
        XCTAssertEqual(loaded.snapRightHalf, stored.snapRightHalf)
        XCTAssertEqual(loaded.enterFullScreen, WindowControlShortcutSet.defaults.enterFullScreen)
        XCTAssertEqual(loaded.restorePreviousFrame, WindowControlShortcutSet.defaults.restorePreviousFrame)
        XCTAssertNil(loaded.snapTopLeftQuarter)
    }

    func testRejectsDuplicateHalfSnapShortcut() {
        let message = WindowControlShortcutConflict.message(
            for: WindowControlShortcutSet.defaults.snapLeftHalf!,
            assigning: .snapRightHalf,
            in: .defaults
        )
        XCTAssertEqual(message, "Already used by Snap to Left Half.")
    }
}

private final class ShortcutTestIslandHotkey: GlobalHotkeyRegistering {
    var onPressed: (() -> Void)?
    private(set) var attempts: [KeyboardShortcut] = []
    private(set) var unregisterCount = 0

    func register(keyCode: UInt32, modifiers: UInt32) -> Bool {
        attempts.append(KeyboardShortcut(keyCode: keyCode, modifiers: modifiers))
        return true
    }

    func unregister() {
        unregisterCount += 1
    }
}

private final class RecordingHotkey: WindowControlHotkeyRegistering {
    var onAction: ((WindowControlAction) -> Void)?
    var failNextActions: Set<WindowControlAction> = []
    private(set) var registerCount = 0
    private(set) var unregisterCount = 0
    private(set) var lastRegistered: WindowControlShortcutSet?
    private(set) var lastExcluded: Set<WindowControlAction> = []

    @discardableResult
    func register(
        _ shortcuts: WindowControlShortcutSet,
        excluding unavailable: Set<WindowControlAction>
    ) -> Set<WindowControlAction> {
        registerCount += 1
        lastRegistered = shortcuts
        lastExcluded = unavailable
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

private final class ShortcutTestArrowTap: WindowControlArrowTapping {
    var onEvent: ((WindowControlArrowEvent) -> Bool)?
    private(set) var isTapping = false
    func start() -> Bool {
        isTapping = true
        return true
    }
    func stop() {
        isTapping = false
        onEvent = nil
    }
}

private final class ShortcutTestDragTap: WindowControlDragSnapTapping {
    var onEvent: ((WindowControlResizePointerEvent) -> Bool)?
    private(set) var isTapping = false
    func start() -> Bool {
        isTapping = true
        return true
    }
    func stop() {
        isTapping = false
        onEvent = nil
    }
}

private final class ShortcutTestPreview: WindowControlSnapPreviewing {
    func show(appKitFrame: CGRect) {}
    func hide() {}
}

private final class ShortcutTestResizeTap: WindowControlResizeTapping {
    var onEvent: ((WindowControlResizePointerEvent) -> Bool)?
    private(set) var isTapping = false
    func start() -> Bool {
        isTapping = true
        return true
    }
    func stop() {
        isTapping = false
        onEvent = nil
    }
}
