import AppKit
import Carbon
import Foundation

/// A global shortcut stored as a virtual key code plus Carbon modifier flags.
public struct KeyboardShortcut: Codable, Equatable, Hashable, Sendable {
    public var keyCode: UInt32
    public var modifiers: UInt32

    public static let carbonModifierMask = UInt32(controlKey | optionKey | shiftKey | cmdKey)
    public static let requiredModifierMask = UInt32(controlKey | optionKey | cmdKey)
    public static let escapeKeyCode: UInt32 = 53

    public init(keyCode: UInt32, modifiers: UInt32) {
        self.keyCode = keyCode
        self.modifiers = modifiers & Self.carbonModifierMask
    }

    public init(keyCode: UInt16, cocoaModifiers: NSEvent.ModifierFlags) {
        self.init(keyCode: UInt32(keyCode), modifiers: Self.carbonModifiers(from: cocoaModifiers))
    }

    public var hasRequiredModifier: Bool {
        modifiers & Self.requiredModifierMask != 0
    }

    public var isValid: Bool {
        keyCode < 128 && keyCode != Self.escapeKeyCode && hasRequiredModifier
    }

    public var displayString: String {
        modifierDisplayString + Self.keyDisplayName(for: keyCode)
    }

    public var modifierDisplayString: String {
        var label = ""
        if modifiers & UInt32(controlKey) != 0 { label += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { label += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { label += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { label += "⌘" }
        return label
    }

    public static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        let cocoa = flags.intersection(.deviceIndependentFlagsMask)
        var carbon: UInt32 = 0
        if cocoa.contains(.control) { carbon |= UInt32(controlKey) }
        if cocoa.contains(.option) { carbon |= UInt32(optionKey) }
        if cocoa.contains(.shift) { carbon |= UInt32(shiftKey) }
        if cocoa.contains(.command) { carbon |= UInt32(cmdKey) }
        return carbon
    }

    public static func keyDisplayName(for keyCode: UInt32) -> String {
        if let special = specialKeyNames[keyCode] {
            return special
        }
        if let layout = layoutCharacter(for: keyCode), !layout.isEmpty {
            return layout
        }
        if let ansi = ansiKeyNames[keyCode] {
            return ansi
        }
        return "Key \(keyCode)"
    }

    private static let specialKeyNames: [UInt32: String] = [
        36: "↩",
        48: "⇥",
        49: "Space",
        51: "⌫",
        53: "⎋",
        76: "⌤",
        96: "F5",
        97: "F6",
        98: "F7",
        99: "F3",
        100: "F8",
        101: "F9",
        103: "F11",
        105: "F13",
        106: "F16",
        107: "F14",
        109: "F10",
        111: "F12",
        113: "F15",
        114: "Help",
        115: "↖",
        116: "⇞",
        117: "⌦",
        118: "F4",
        119: "↘",
        120: "F2",
        121: "⇟",
        122: "F1",
        123: "←",
        124: "→",
        125: "↓",
        126: "↑"
    ]

    private static let ansiKeyNames: [UInt32: String] = [
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V",
        11: "B", 12: "Q", 13: "W", 14: "E", 15: "R", 16: "Y", 17: "T", 18: "1", 19: "2",
        20: "3", 21: "4", 22: "6", 23: "5", 24: "=", 25: "9", 26: "7", 27: "-", 28: "8",
        29: "0", 30: "]", 31: "O", 32: "U", 33: "[", 34: "I", 35: "P", 37: "L", 38: "J",
        39: "'", 40: "K", 41: ";", 42: "\\", 43: ",", 44: "/", 45: "N", 46: "M", 47: ".",
        50: "`"
    ]

    private static func layoutCharacter(for keyCode: UInt32) -> String? {
        let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue()
            ?? TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue()
        guard let source,
              let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else { return nil }

        let data = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue()
        guard let bytes = CFDataGetBytePtr(data) else { return nil }
        let layout = UnsafeRawPointer(bytes).assumingMemoryBound(to: UCKeyboardLayout.self)

        var deadKeyState: UInt32 = 0
        var length = 0
        var chars = [UniChar](repeating: 0, count: 4)
        let status = UCKeyTranslate(
            layout,
            UInt16(keyCode),
            UInt16(kUCKeyActionDisplay),
            0,
            UInt32(LMGetKbdType()),
            OptionBits(kUCKeyTranslateNoDeadKeysBit),
            &deadKeyState,
            chars.count,
            &length,
            &chars
        )
        guard status == noErr, length > 0 else { return nil }
        let translated = String(utf16CodeUnits: chars, count: length)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = translated.first, !first.isNewline else { return nil }
        if first.isLetter {
            return translated.uppercased()
        }
        return translated
    }
}

protocol ShortcutConflictProviding {
    func shortcutConflictTitle(for shortcut: KeyboardShortcut) -> String?
}

/// Morganizer shortcuts that custom bindings must not reuse.
public enum MorganizerReservedShortcut {
    public static let toggleIsland = KeyboardShortcut(
        keyCode: 49,
        modifiers: UInt32(optionKey)
    )
    public static let clipboardHistory = KeyboardShortcut(
        keyCode: UInt32(kVK_ANSI_V),
        modifiers: UInt32(cmdKey | shiftKey)
    )
    public static let windowUndo = KeyboardShortcut(
        keyCode: UInt32(kVK_ANSI_Z),
        modifiers: UInt32(controlKey | optionKey)
    )

    public static func title(
        for shortcut: KeyboardShortcut,
        islandToggleShortcut: KeyboardShortcut? = SettingsStore.shared.islandToggleShortcut
    ) -> String? {
        if shortcut == islandToggleShortcut { return "the island" }
        if shortcut == clipboardHistory { return "Clipboard History" }
        if shortcut == windowUndo { return "Window Undo" }
        return nil
    }
}
