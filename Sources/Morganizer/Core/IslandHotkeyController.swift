final class IslandHotkeyController {
    private let settings: SettingsStore
    private let hotkey: GlobalHotkeyRegistering
    private let extraConflictTitle: (KeyboardShortcut) -> String?
    private let registrationFailureMessage = "Could not register this shortcut. It may already be in use."
    private var isRecording = false
    private var isRegistered = false

    init(
        settings: SettingsStore,
        hotkey: GlobalHotkeyRegistering = GlobalHotkey(),
        extraConflictTitle: @escaping (KeyboardShortcut) -> String? = { _ in nil },
        onPressed: (() -> Void)? = nil
    ) {
        self.settings = settings
        self.hotkey = hotkey
        self.extraConflictTitle = extraConflictTitle
        hotkey.onPressed = onPressed
    }

    func start() {
        guard !isRecording, !isRegistered else { return }
        register(settings.islandToggleShortcut)
    }

    func stop() {
        isRecording = false
        unregister()
    }

    func beginRecording() {
        guard !isRecording else { return }
        isRecording = true
        unregister()
    }

    func endRecording() {
        guard isRecording else { return }
        isRecording = false
        start()
    }

    func apply(_ shortcut: KeyboardShortcut) -> String? {
        let shortcut = KeyboardShortcut(keyCode: shortcut.keyCode, modifiers: shortcut.modifiers)
        guard shortcut.hasRequiredModifier, shortcut.isValid else {
            return "Use Control, Option, or Command."
        }
        if let title = MorganizerReservedShortcut.title(for: shortcut, islandToggleShortcut: nil)
            ?? extraConflictTitle(shortcut) {
            return "Already used by \(title)."
        }

        let previous = settings.islandToggleShortcut
        if shortcut == previous {
            guard !isRecording else { return nil }
            return register(shortcut) ? nil : registrationFailureMessage
        }

        let succeeded = register(shortcut)
        if !succeeded {
            register(previous)
        }
        if isRecording {
            unregister()
        }
        guard succeeded else {
            return registrationFailureMessage
        }

        settings.islandToggleShortcut = shortcut
        return nil
    }

    func resetToDefault() -> String? {
        apply(MorganizerReservedShortcut.toggleIsland)
    }

    @discardableResult
    private func register(_ shortcut: KeyboardShortcut) -> Bool {
        isRegistered = hotkey.register(keyCode: shortcut.keyCode, modifiers: shortcut.modifiers)
        return isRegistered
    }

    private func unregister() {
        hotkey.unregister()
        isRegistered = false
    }
}
