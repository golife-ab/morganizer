import Carbon
import Foundation

public enum WindowControlAction: Equatable, Hashable, Sendable, CaseIterable {
    case moveToNextDisplay
    case forceSixteenNine
    case center
    case snapLeftHalf
    case snapRightHalf
    case enterFullScreen
    case restorePreviousFrame
    case snapTopLeftQuarter
    case snapTopRightQuarter
    case snapBottomLeftQuarter
    case snapBottomRightQuarter

    public var settingsTitle: String {
        switch self {
        case .moveToNextDisplay: return "Move to Next Display"
        case .forceSixteenNine: return "Resize to 16:9"
        case .center: return "Center Window"
        case .snapLeftHalf: return "Snap to Left Half"
        case .snapRightHalf: return "Snap to Right Half"
        case .enterFullScreen: return "Enter Full Screen"
        case .restorePreviousFrame: return "Restore Last Size"
        case .snapTopLeftQuarter: return "Snap to Top Left Quarter"
        case .snapTopRightQuarter: return "Snap to Top Right Quarter"
        case .snapBottomLeftQuarter: return "Snap to Bottom Left Quarter"
        case .snapBottomRightQuarter: return "Snap to Bottom Right Quarter"
        }
    }

    public var overviewTitle: String {
        switch self {
        case .moveToNextDisplay: return "Move to next display"
        case .forceSixteenNine: return "Force 16:9"
        case .center: return "Center on display"
        case .snapLeftHalf: return "Snap to left half"
        case .snapRightHalf: return "Snap to right half"
        case .enterFullScreen: return "Enter full screen"
        case .restorePreviousFrame: return "Restore last size"
        case .snapTopLeftQuarter: return "Snap to top left quarter"
        case .snapTopRightQuarter: return "Snap to top right quarter"
        case .snapBottomLeftQuarter: return "Snap to bottom left quarter"
        case .snapBottomRightQuarter: return "Snap to bottom right quarter"
        }
    }

    /// Snap, fullscreen, restore, and quarter actions that can be disabled or unbound.
    public var isSnapAction: Bool {
        switch self {
        case .snapLeftHalf, .snapRightHalf, .enterFullScreen, .restorePreviousFrame,
             .snapTopLeftQuarter, .snapTopRightQuarter, .snapBottomLeftQuarter, .snapBottomRightQuarter:
            return true
        case .moveToNextDisplay, .forceSixteenNine, .center:
            return false
        }
    }

    public var storesRestoreFrame: Bool {
        switch self {
        case .snapLeftHalf, .snapRightHalf, .enterFullScreen,
             .snapTopLeftQuarter, .snapTopRightQuarter, .snapBottomLeftQuarter, .snapBottomRightQuarter:
            return true
        case .moveToNextDisplay, .forceSixteenNine, .center, .restorePreviousFrame:
            return false
        }
    }
}

public struct WindowControlShortcutSet: Codable, Equatable, Sendable {
    public var moveToNextDisplay: KeyboardShortcut?
    public var forceSixteenNine: KeyboardShortcut?
    public var center: KeyboardShortcut?
    public var snapLeftHalf: KeyboardShortcut?
    public var snapRightHalf: KeyboardShortcut?
    public var enterFullScreen: KeyboardShortcut?
    public var restorePreviousFrame: KeyboardShortcut?
    public var snapTopLeftQuarter: KeyboardShortcut?
    public var snapTopRightQuarter: KeyboardShortcut?
    public var snapBottomLeftQuarter: KeyboardShortcut?
    public var snapBottomRightQuarter: KeyboardShortcut?
    public var snapLeftHalfEnabled: Bool
    public var snapRightHalfEnabled: Bool
    public var enterFullScreenEnabled: Bool
    public var restorePreviousFrameEnabled: Bool
    public var snapTopLeftQuarterEnabled: Bool
    public var snapTopRightQuarterEnabled: Bool
    public var snapBottomLeftQuarterEnabled: Bool
    public var snapBottomRightQuarterEnabled: Bool

    public static let chordModifiers = UInt32(controlKey | optionKey)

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
        ),
        snapLeftHalf: KeyboardShortcut(
            keyCode: UInt32(kVK_LeftArrow),
            modifiers: UInt32(controlKey | optionKey)
        ),
        snapRightHalf: KeyboardShortcut(
            keyCode: UInt32(kVK_RightArrow),
            modifiers: UInt32(controlKey | optionKey)
        ),
        enterFullScreen: KeyboardShortcut(
            keyCode: UInt32(kVK_UpArrow),
            modifiers: UInt32(controlKey | optionKey)
        ),
        restorePreviousFrame: KeyboardShortcut(
            keyCode: UInt32(kVK_DownArrow),
            modifiers: UInt32(controlKey | optionKey)
        ),
        snapTopLeftQuarter: nil,
        snapTopRightQuarter: nil,
        snapBottomLeftQuarter: nil,
        snapBottomRightQuarter: nil,
        snapLeftHalfEnabled: true,
        snapRightHalfEnabled: true,
        enterFullScreenEnabled: true,
        restorePreviousFrameEnabled: true,
        snapTopLeftQuarterEnabled: true,
        snapTopRightQuarterEnabled: true,
        snapBottomLeftQuarterEnabled: true,
        snapBottomRightQuarterEnabled: true
    )

    public init(
        moveToNextDisplay: KeyboardShortcut?,
        forceSixteenNine: KeyboardShortcut?,
        center: KeyboardShortcut?,
        snapLeftHalf: KeyboardShortcut?,
        snapRightHalf: KeyboardShortcut?,
        enterFullScreen: KeyboardShortcut?,
        restorePreviousFrame: KeyboardShortcut?,
        snapTopLeftQuarter: KeyboardShortcut?,
        snapTopRightQuarter: KeyboardShortcut?,
        snapBottomLeftQuarter: KeyboardShortcut?,
        snapBottomRightQuarter: KeyboardShortcut?,
        snapLeftHalfEnabled: Bool,
        snapRightHalfEnabled: Bool,
        enterFullScreenEnabled: Bool,
        restorePreviousFrameEnabled: Bool,
        snapTopLeftQuarterEnabled: Bool,
        snapTopRightQuarterEnabled: Bool,
        snapBottomLeftQuarterEnabled: Bool,
        snapBottomRightQuarterEnabled: Bool
    ) {
        self.moveToNextDisplay = moveToNextDisplay
        self.forceSixteenNine = forceSixteenNine
        self.center = center
        self.snapLeftHalf = snapLeftHalf
        self.snapRightHalf = snapRightHalf
        self.enterFullScreen = enterFullScreen
        self.restorePreviousFrame = restorePreviousFrame
        self.snapTopLeftQuarter = snapTopLeftQuarter
        self.snapTopRightQuarter = snapTopRightQuarter
        self.snapBottomLeftQuarter = snapBottomLeftQuarter
        self.snapBottomRightQuarter = snapBottomRightQuarter
        self.snapLeftHalfEnabled = snapLeftHalfEnabled
        self.snapRightHalfEnabled = snapRightHalfEnabled
        self.enterFullScreenEnabled = enterFullScreenEnabled
        self.restorePreviousFrameEnabled = restorePreviousFrameEnabled
        self.snapTopLeftQuarterEnabled = snapTopLeftQuarterEnabled
        self.snapTopRightQuarterEnabled = snapTopRightQuarterEnabled
        self.snapBottomLeftQuarterEnabled = snapBottomLeftQuarterEnabled
        self.snapBottomRightQuarterEnabled = snapBottomRightQuarterEnabled
    }

    private enum CodingKeys: String, CodingKey {
        case moveToNextDisplay
        case forceSixteenNine
        case center
        case snapLeftHalf
        case snapRightHalf
        case fillVisibleFrame
        case enterFullScreen
        case restorePreviousFrame
        case snapTopLeftQuarter
        case snapTopRightQuarter
        case snapBottomLeftQuarter
        case snapBottomRightQuarter
        case snapLeftHalfEnabled
        case snapRightHalfEnabled
        case enterFullScreenEnabled
        case fillVisibleFrameEnabled
        case restorePreviousFrameEnabled
        case snapTopLeftQuarterEnabled
        case snapTopRightQuarterEnabled
        case snapBottomLeftQuarterEnabled
        case snapBottomRightQuarterEnabled
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let fallback = Self.defaults
        moveToNextDisplay = try Self.decodeShortcut(
            container,
            key: .moveToNextDisplay,
            fallback: fallback.moveToNextDisplay
        )
        forceSixteenNine = try Self.decodeShortcut(
            container,
            key: .forceSixteenNine,
            fallback: fallback.forceSixteenNine
        )
        center = try Self.decodeShortcut(container, key: .center, fallback: fallback.center)
        snapLeftHalf = try Self.decodeShortcut(
            container,
            key: .snapLeftHalf,
            fallback: fallback.snapLeftHalf
        )
        snapRightHalf = try Self.decodeShortcut(
            container,
            key: .snapRightHalf,
            fallback: fallback.snapRightHalf
        )
        if container.contains(.enterFullScreen) {
            enterFullScreen = try Self.decodeShortcut(
                container,
                key: .enterFullScreen,
                fallback: fallback.enterFullScreen
            )
        } else {
            enterFullScreen = try Self.decodeShortcut(
                container,
                key: .fillVisibleFrame,
                fallback: fallback.enterFullScreen
            )
        }
        restorePreviousFrame = try Self.decodeShortcut(
            container,
            key: .restorePreviousFrame,
            fallback: fallback.restorePreviousFrame
        )
        snapTopLeftQuarter = try Self.decodeShortcut(
            container,
            key: .snapTopLeftQuarter,
            fallback: fallback.snapTopLeftQuarter
        )
        snapTopRightQuarter = try Self.decodeShortcut(
            container,
            key: .snapTopRightQuarter,
            fallback: fallback.snapTopRightQuarter
        )
        snapBottomLeftQuarter = try Self.decodeShortcut(
            container,
            key: .snapBottomLeftQuarter,
            fallback: fallback.snapBottomLeftQuarter
        )
        snapBottomRightQuarter = try Self.decodeShortcut(
            container,
            key: .snapBottomRightQuarter,
            fallback: fallback.snapBottomRightQuarter
        )
        snapLeftHalfEnabled = try container.decodeIfPresent(Bool.self, forKey: .snapLeftHalfEnabled)
            ?? fallback.snapLeftHalfEnabled
        snapRightHalfEnabled = try container.decodeIfPresent(Bool.self, forKey: .snapRightHalfEnabled)
            ?? fallback.snapRightHalfEnabled
        if container.contains(.enterFullScreenEnabled) {
            enterFullScreenEnabled = try container.decodeIfPresent(Bool.self, forKey: .enterFullScreenEnabled)
                ?? fallback.enterFullScreenEnabled
        } else {
            enterFullScreenEnabled = try container.decodeIfPresent(Bool.self, forKey: .fillVisibleFrameEnabled)
                ?? fallback.enterFullScreenEnabled
        }
        restorePreviousFrameEnabled = try container.decodeIfPresent(
            Bool.self,
            forKey: .restorePreviousFrameEnabled
        ) ?? fallback.restorePreviousFrameEnabled
        snapTopLeftQuarterEnabled = try container.decodeIfPresent(
            Bool.self,
            forKey: .snapTopLeftQuarterEnabled
        ) ?? fallback.snapTopLeftQuarterEnabled
        snapTopRightQuarterEnabled = try container.decodeIfPresent(
            Bool.self,
            forKey: .snapTopRightQuarterEnabled
        ) ?? fallback.snapTopRightQuarterEnabled
        snapBottomLeftQuarterEnabled = try container.decodeIfPresent(
            Bool.self,
            forKey: .snapBottomLeftQuarterEnabled
        ) ?? fallback.snapBottomLeftQuarterEnabled
        snapBottomRightQuarterEnabled = try container.decodeIfPresent(
            Bool.self,
            forKey: .snapBottomRightQuarterEnabled
        ) ?? fallback.snapBottomRightQuarterEnabled
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try Self.encodeShortcut(moveToNextDisplay, to: &container, key: .moveToNextDisplay)
        try Self.encodeShortcut(forceSixteenNine, to: &container, key: .forceSixteenNine)
        try Self.encodeShortcut(center, to: &container, key: .center)
        try Self.encodeShortcut(snapLeftHalf, to: &container, key: .snapLeftHalf)
        try Self.encodeShortcut(snapRightHalf, to: &container, key: .snapRightHalf)
        try Self.encodeShortcut(enterFullScreen, to: &container, key: .enterFullScreen)
        try Self.encodeShortcut(enterFullScreen, to: &container, key: .fillVisibleFrame)
        try Self.encodeShortcut(restorePreviousFrame, to: &container, key: .restorePreviousFrame)
        try Self.encodeShortcut(snapTopLeftQuarter, to: &container, key: .snapTopLeftQuarter)
        try Self.encodeShortcut(snapTopRightQuarter, to: &container, key: .snapTopRightQuarter)
        try Self.encodeShortcut(snapBottomLeftQuarter, to: &container, key: .snapBottomLeftQuarter)
        try Self.encodeShortcut(snapBottomRightQuarter, to: &container, key: .snapBottomRightQuarter)
        try container.encode(snapLeftHalfEnabled, forKey: .snapLeftHalfEnabled)
        try container.encode(snapRightHalfEnabled, forKey: .snapRightHalfEnabled)
        try container.encode(enterFullScreenEnabled, forKey: .enterFullScreenEnabled)
        try container.encode(restorePreviousFrameEnabled, forKey: .restorePreviousFrameEnabled)
        try container.encode(snapTopLeftQuarterEnabled, forKey: .snapTopLeftQuarterEnabled)
        try container.encode(snapTopRightQuarterEnabled, forKey: .snapTopRightQuarterEnabled)
        try container.encode(snapBottomLeftQuarterEnabled, forKey: .snapBottomLeftQuarterEnabled)
        try container.encode(snapBottomRightQuarterEnabled, forKey: .snapBottomRightQuarterEnabled)
    }

    public subscript(_ action: WindowControlAction) -> KeyboardShortcut? {
        get {
            switch action {
            case .moveToNextDisplay: return moveToNextDisplay
            case .forceSixteenNine: return forceSixteenNine
            case .center: return center
            case .snapLeftHalf: return snapLeftHalf
            case .snapRightHalf: return snapRightHalf
            case .enterFullScreen: return enterFullScreen
            case .restorePreviousFrame: return restorePreviousFrame
            case .snapTopLeftQuarter: return snapTopLeftQuarter
            case .snapTopRightQuarter: return snapTopRightQuarter
            case .snapBottomLeftQuarter: return snapBottomLeftQuarter
            case .snapBottomRightQuarter: return snapBottomRightQuarter
            }
        }
        set {
            switch action {
            case .moveToNextDisplay: moveToNextDisplay = newValue
            case .forceSixteenNine: forceSixteenNine = newValue
            case .center: center = newValue
            case .snapLeftHalf: snapLeftHalf = newValue
            case .snapRightHalf: snapRightHalf = newValue
            case .enterFullScreen: enterFullScreen = newValue
            case .restorePreviousFrame: restorePreviousFrame = newValue
            case .snapTopLeftQuarter: snapTopLeftQuarter = newValue
            case .snapTopRightQuarter: snapTopRightQuarter = newValue
            case .snapBottomLeftQuarter: snapBottomLeftQuarter = newValue
            case .snapBottomRightQuarter: snapBottomRightQuarter = newValue
            }
        }
    }

    public func isEnabled(_ action: WindowControlAction) -> Bool {
        switch action {
        case .moveToNextDisplay, .forceSixteenNine, .center:
            return true
        case .snapLeftHalf: return snapLeftHalfEnabled
        case .snapRightHalf: return snapRightHalfEnabled
        case .enterFullScreen: return enterFullScreenEnabled
        case .restorePreviousFrame: return restorePreviousFrameEnabled
        case .snapTopLeftQuarter: return snapTopLeftQuarterEnabled
        case .snapTopRightQuarter: return snapTopRightQuarterEnabled
        case .snapBottomLeftQuarter: return snapBottomLeftQuarterEnabled
        case .snapBottomRightQuarter: return snapBottomRightQuarterEnabled
        }
    }

    public mutating func setEnabled(_ enabled: Bool, for action: WindowControlAction) {
        switch action {
        case .moveToNextDisplay, .forceSixteenNine, .center:
            return
        case .snapLeftHalf: snapLeftHalfEnabled = enabled
        case .snapRightHalf: snapRightHalfEnabled = enabled
        case .enterFullScreen: enterFullScreenEnabled = enabled
        case .restorePreviousFrame: restorePreviousFrameEnabled = enabled
        case .snapTopLeftQuarter: snapTopLeftQuarterEnabled = enabled
        case .snapTopRightQuarter: snapTopRightQuarterEnabled = enabled
        case .snapBottomLeftQuarter: snapBottomLeftQuarterEnabled = enabled
        case .snapBottomRightQuarter: snapBottomRightQuarterEnabled = enabled
        }
    }

    public func displayString(for action: WindowControlAction) -> String {
        self[action]?.displayString ?? "None"
    }

    public var compactLabel: String {
        WindowControlAction.allCases.compactMap { action -> String? in
            guard isEnabled(action), let shortcut = self[action] else { return nil }
            return shortcut.displayString
        }.joined(separator: "  ")
    }

    public func sanitized(
        islandToggleShortcut: KeyboardShortcut = SettingsStore.shared.islandToggleShortcut
    ) -> WindowControlShortcutSet {
        var result = self
        if Self.defaults.hasReservedConflict(islandToggleShortcut: islandToggleShortcut)
            || WindowControlAction.allCases.contains(where: { self[$0] == islandToggleShortcut }) {
            let unavailable = unavailableActions(islandToggleShortcut: islandToggleShortcut)
            var used = Set(
                WindowControlAction.allCases
                    .filter { !unavailable.contains($0) }
                    .compactMap { self[$0] }
            )
            for action in WindowControlAction.allCases where unavailable.contains(action) {
                guard let fallback = Self.defaults[action] else {
                    result[action] = nil
                    continue
                }
                if MorganizerReservedShortcut.title(for: fallback, islandToggleShortcut: islandToggleShortcut) == nil,
                   used.insert(fallback).inserted {
                    result[action] = fallback
                }
            }
            return result
        }
        for action in WindowControlAction.allCases {
            guard let shortcut = result[action] else { continue }
            if !shortcut.isValid {
                result[action] = Self.defaults[action]
            }
        }
        if result.hasInternalConflict || result.hasReservedConflict(islandToggleShortcut: islandToggleShortcut) {
            var restored = Self.defaults
            for action in WindowControlAction.allCases {
                restored.setEnabled(result.isEnabled(action), for: action)
            }
            return restored
        }
        return result
    }

    func unavailableActions(islandToggleShortcut: KeyboardShortcut) -> Set<WindowControlAction> {
        var used = Set<KeyboardShortcut>()
        return Set(WindowControlAction.allCases.filter { action in
            guard let shortcut = self[action] else { return false }
            return !shortcut.isValid
                || MorganizerReservedShortcut.title(for: shortcut, islandToggleShortcut: islandToggleShortcut) != nil
                || !used.insert(shortcut).inserted
        })
    }

    func resettingToDefaults(islandToggleShortcut: KeyboardShortcut)
        -> (shortcuts: WindowControlShortcutSet, messages: [WindowControlAction: String]) {
        let actions = WindowControlAction.allCases
        var messages: [WindowControlAction: String] = [:]
        for action in actions {
            guard let shortcut = Self.defaults[action] else { continue }
            if let title = MorganizerReservedShortcut.title(for: shortcut, islandToggleShortcut: islandToggleShortcut) {
                messages[action] = "Could not reset to \(shortcut.displayString). Already used by \(title)."
            }
        }

        // A retained custom binding can also occupy another action's default.
        var retained = Array(messages.keys)
        while let action = retained.popLast() {
            for other in actions where messages[other] == nil && Self.defaults[other] == self[action] {
                let occupied = self[action]?.displayString ?? "None"
                messages[other] = "Could not reset to \(occupied). Already used by \(action.settingsTitle)."
                retained.append(other)
            }
        }

        var result = self
        for action in actions where messages[action] == nil {
            result[action] = Self.defaults[action]
        }
        return (result, messages)
    }

    public var hasInternalConflict: Bool {
        let values = WindowControlAction.allCases.compactMap { self[$0] }
        return Set(values).count != values.count
    }

    public var hasReservedConflict: Bool {
        hasReservedConflict(islandToggleShortcut: SettingsStore.shared.islandToggleShortcut)
    }

    private func hasReservedConflict(islandToggleShortcut: KeyboardShortcut) -> Bool {
        WindowControlAction.allCases.contains { action in
            guard let shortcut = self[action] else { return false }
            return MorganizerReservedShortcut.title(for: shortcut, islandToggleShortcut: islandToggleShortcut) != nil
        }
    }

    public func action(matching shortcut: KeyboardShortcut) -> WindowControlAction? {
        WindowControlAction.allCases.first { isEnabled($0) && self[$0] == shortcut }
    }

    public static func cornerAction(first: UInt32, second: UInt32) -> WindowControlAction? {
        let keys = Set([first, second])
        if keys == [UInt32(kVK_LeftArrow), UInt32(kVK_UpArrow)] { return .snapTopLeftQuarter }
        if keys == [UInt32(kVK_RightArrow), UInt32(kVK_UpArrow)] { return .snapTopRightQuarter }
        if keys == [UInt32(kVK_LeftArrow), UInt32(kVK_DownArrow)] { return .snapBottomLeftQuarter }
        if keys == [UInt32(kVK_RightArrow), UInt32(kVK_DownArrow)] { return .snapBottomRightQuarter }
        return nil
    }

    public static func singleArrowAction(for keyCode: UInt32) -> WindowControlAction? {
        switch keyCode {
        case UInt32(kVK_LeftArrow): return .snapLeftHalf
        case UInt32(kVK_RightArrow): return .snapRightHalf
        case UInt32(kVK_UpArrow): return .enterFullScreen
        case UInt32(kVK_DownArrow): return .restorePreviousFrame
        default: return nil
        }
    }

    private static func decodeShortcut(
        _ container: KeyedDecodingContainer<CodingKeys>,
        key: CodingKeys,
        fallback: KeyboardShortcut?
    ) throws -> KeyboardShortcut? {
        guard container.contains(key) else { return fallback }
        if try container.decodeNil(forKey: key) { return nil }
        return try container.decode(KeyboardShortcut.self, forKey: key)
    }

    private static func encodeShortcut(
        _ shortcut: KeyboardShortcut?,
        to container: inout KeyedEncodingContainer<CodingKeys>,
        key: CodingKeys
    ) throws {
        if let shortcut {
            try container.encode(shortcut, forKey: key)
        } else {
            try container.encodeNil(forKey: key)
        }
    }
}

public enum WindowControlShortcutConflict {
    public static func message(
        for shortcut: KeyboardShortcut,
        assigning action: WindowControlAction,
        in set: WindowControlShortcutSet,
        islandToggleShortcut: KeyboardShortcut = SettingsStore.shared.islandToggleShortcut
    ) -> String? {
        guard shortcut.isValid else {
            return "Use Control, Option, or Command."
        }
        if let reserved = MorganizerReservedShortcut.title(for: shortcut, islandToggleShortcut: islandToggleShortcut) {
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

    var islandToggleShortcut: KeyboardShortcut {
        SettingsStore.loadIslandToggleShortcut(defaults: defaults)
    }

    public func load() -> WindowControlShortcutSet {
        guard let data = defaults.data(forKey: Self.defaultsKey) else {
            return .defaults
        }
        guard let decoded = try? JSONDecoder().decode(WindowControlShortcutSet.self, from: data) else {
            return .defaults
        }
        return decoded.sanitized(islandToggleShortcut: islandToggleShortcut)
    }

    public func save(_ shortcuts: WindowControlShortcutSet) {
        guard let data = try? JSONEncoder().encode(shortcuts) else { return }
        defaults.set(data, forKey: Self.defaultsKey)
    }

    public func reset() {
        save(load().resettingToDefaults(islandToggleShortcut: islandToggleShortcut).shortcuts)
    }
}
