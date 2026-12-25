import Carbon
import Foundation

public enum WindowControlAction: Equatable, Hashable, Sendable, CaseIterable {
    case moveToNextDisplay
    case forceSixteenNine
    case center

    public var settingsTitle: String {
        switch self {
        case .moveToNextDisplay: return "Move to Next Display"
        case .forceSixteenNine: return "Resize to 16:9"
        case .center: return "Center Window"
        }
    }

    public var overviewTitle: String {
        switch self {
        case .moveToNextDisplay: return "Move to next display"
        case .forceSixteenNine: return "Force 16:9"
        case .center: return "Center on display"
        }
    }
}

public struct WindowControlShortcutSet: Codable, Equatable, Sendable {
    public var moveToNextDisplay: KeyboardShortcut
    public var forceSixteenNine: KeyboardShortcut
    public var center: KeyboardShortcut

    public static let defaults = WindowControlShortcutSet(
        moveToNextDisplay: KeyboardShortcut(
            keyCode: UInt32(kVK_ANSI_M),
            modifiers: UInt32(controlKey | optionKey)
        ),
        forceSixteenNine: KeyboardShortcut(
            keyCode: UInt32(kVK_ANSI_F),
            modifiers: UInt32(controlKey | optionKey)
        ),
        center: KeyboardShortcut(
            keyCode: UInt32(kVK_ANSI_C),
            modifiers: UInt32(controlKey | optionKey)
        )
    )

    public init(
        moveToNextDisplay: KeyboardShortcut,
        forceSixteenNine: KeyboardShortcut,
        center: KeyboardShortcut
    ) {
        self.moveToNextDisplay = moveToNextDisplay
        self.forceSixteenNine = forceSixteenNine
        self.center = center
    }

    public subscript(_ action: WindowControlAction) -> KeyboardShortcut {
        get {
            switch action {
            case .moveToNextDisplay: return moveToNextDisplay
            case .forceSixteenNine: return forceSixteenNine
            case .center: return center
            }
        }
        set {
            switch action {
            case .moveToNextDisplay: moveToNextDisplay = newValue
            case .forceSixteenNine: forceSixteenNine = newValue
            case .center: center = newValue
            }
        }
    }

    public var compactLabel: String {
        WindowControlAction.allCases.map { self[$0].displayString }.joined(separator: "  ")
    }

    public func sanitized() -> WindowControlShortcutSet {
        var result = self
        for action in WindowControlAction.allCases where !result[action].isValid {
            result[action] = Self.defaults[action]
        }
        if result.hasInternalConflict || result.hasReservedConflict {
            return .defaults
        }
        return result
    }

    public var hasInternalConflict: Bool {
        let values = WindowControlAction.allCases.map { self[$0] }
        return Set(values).count != values.count
    }

    public var hasReservedConflict: Bool {
        WindowControlAction.allCases.contains { MorganizerReservedShortcut.title(for: self[$0]) != nil }
    }
}

public enum WindowControlShortcutConflict {
    public static func message(
        for shortcut: KeyboardShortcut,
        assigning action: WindowControlAction,
        in set: WindowControlShortcutSet
    ) -> String? {
        guard shortcut.isValid else {
            return "Use Control, Option, or Command."
        }
        if let reserved = MorganizerReservedShortcut.title(for: shortcut) {
            return "Already used by \(reserved)."
        }
        for other in WindowControlAction.allCases where other != action {
            if set[other] == shortcut {
                return "Already used by \(other.settingsTitle)."
            }
        }
        return nil
    }
}

public struct WindowControlShortcutStore {
    public static let defaultsKey = "se.golife.morganizer.module.window-control.shortcuts"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> WindowControlShortcutSet {
        guard let data = defaults.data(forKey: Self.defaultsKey) else {
            return .defaults
        }
        guard let decoded = try? JSONDecoder().decode(WindowControlShortcutSet.self, from: data) else {
            return .defaults
        }
        return decoded.sanitized()
    }

    public func save(_ shortcuts: WindowControlShortcutSet) {
        guard let data = try? JSONEncoder().encode(shortcuts) else { return }
        defaults.set(data, forKey: Self.defaultsKey)
    }

    public func reset() {
        save(.defaults)
    }
}
