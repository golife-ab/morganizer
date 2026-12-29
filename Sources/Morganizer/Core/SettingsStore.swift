import Combine
import Foundation

/// Persists app-level preferences and per-module enabled / Island visibility flags in UserDefaults.
public final class SettingsStore: ObservableObject {
    public static let shared = SettingsStore()

    public struct ModuleEnabledChange: Equatable {
        public let id: String
        public let enabled: Bool
    }

    public struct ModuleIslandVisibilityChange: Equatable {
        public let id: String
        public let shown: Bool
    }

    private let defaults: UserDefaults

    public enum Key {
        public static let launchAtLogin = "launchAtLogin"
        public static let showMenuBarItem = "showMenuBarItem"
        public static let islandStyle = "islandStyle"
        public static let islandModuleOrder = "islandModuleOrder"
        public static let islandToggleShortcut = "islandToggleShortcut"
        public static let accessibilitySetupDismissed = "accessibilitySetupDismissed"
    }

    let moduleEnabledChanged = PassthroughSubject<ModuleEnabledChange, Never>()
    let moduleIslandVisibilityChanged = PassthroughSubject<ModuleIslandVisibilityChange, Never>()
    let islandModuleOrderChanged = PassthroughSubject<[String], Never>()

    public var islandModuleOrder: [String] {
        get {
            let stored = defaults.array(forKey: Self.storageKey(Key.islandModuleOrder)) ?? []
            return Self.sanitizedModuleOrder(stored.compactMap { $0 as? String })
        }
        set {
            let order = Self.sanitizedModuleOrder(newValue)
            let previous = islandModuleOrder
            defaults.set(order, forKey: Self.storageKey(Key.islandModuleOrder))
            guard order != previous else { return }
            islandModuleOrderChanged.send(order)
            objectWillChange.send()
        }
    }

    @Published public var launchAtLogin: Bool {
        didSet { defaults.set(launchAtLogin, forKey: Self.storageKey(Key.launchAtLogin)) }
    }

    @Published public var showMenuBarItem: Bool {
        didSet { defaults.set(showMenuBarItem, forKey: Self.storageKey(Key.showMenuBarItem)) }
    }

    @Published public var islandStyle: IslandStyle {
        didSet { defaults.set(islandStyle.rawValue, forKey: Self.storageKey(Key.islandStyle)) }
    }

    @Published public internal(set) var islandToggleShortcut: KeyboardShortcut {
        didSet {
            guard let data = try? JSONEncoder().encode(islandToggleShortcut) else { return }
            defaults.set(data, forKey: Self.storageKey(Key.islandToggleShortcut))
        }
    }

    @Published public var accessibilitySetupDismissed: Bool {
        didSet { defaults.set(accessibilitySetupDismissed, forKey: Self.storageKey(Key.accessibilitySetupDismissed)) }
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        launchAtLogin = defaults.bool(forKey: Self.storageKey(Key.launchAtLogin))
        showMenuBarItem = defaults.object(forKey: Self.storageKey(Key.showMenuBarItem)) as? Bool ?? true
        if let raw = defaults.string(forKey: Self.storageKey(Key.islandStyle)),
           let style = IslandStyle(rawValue: raw) {
            islandStyle = style
        } else {
            islandStyle = .automatic
        }
        islandToggleShortcut = Self.loadIslandToggleShortcut(defaults: defaults)
        accessibilitySetupDismissed = defaults.bool(forKey: Self.storageKey(Key.accessibilitySetupDismissed))
    }

    static func loadIslandToggleShortcut(defaults: UserDefaults) -> KeyboardShortcut {
        guard let data = defaults.data(forKey: storageKey(Key.islandToggleShortcut)),
              let decoded = try? JSONDecoder().decode(KeyboardShortcut.self, from: data)
        else { return MorganizerReservedShortcut.toggleIsland }

        let shortcut = KeyboardShortcut(keyCode: decoded.keyCode, modifiers: decoded.modifiers)
        guard shortcut.isValid,
              MorganizerReservedShortcut.title(for: shortcut, islandToggleShortcut: nil) == nil
        else { return MorganizerReservedShortcut.toggleIsland }
        return shortcut
    }

    public func dismissAccessibilitySetup() {
        accessibilitySetupDismissed = true
    }

    public func resetAccessibilitySetupDismissal() {
        accessibilitySetupDismissed = false
    }

    public func isModuleEnabled(id: String) -> Bool {
        let key = moduleEnabledKey(id)
        if defaults.object(forKey: key) == nil { return true }
        return defaults.bool(forKey: key)
    }

    public func setModuleEnabled(id: String, enabled: Bool) {
        let previous = isModuleEnabled(id: id)
        guard previous != enabled else { return }
        defaults.set(enabled, forKey: moduleEnabledKey(id))
        moduleEnabledChanged.send(ModuleEnabledChange(id: id, enabled: enabled))
        objectWillChange.send()
    }

    /// Stored Show in Island preference. Missing keys default to true so existing
    /// installs keep currently enabled modules visible in the Island.
    public func preferredShowInIsland(id: String) -> Bool {
        let key = moduleShowInIslandKey(id)
        if defaults.object(forKey: key) == nil { return true }
        return defaults.bool(forKey: key)
    }

    /// Effective Island tab visibility: the module must be enabled, then the
    /// stored Show in Island preference applies.
    public func isModuleShownInIsland(id: String) -> Bool {
        isModuleEnabled(id: id) && preferredShowInIsland(id: id)
    }

    public func setModuleShownInIsland(id: String, shown: Bool) {
        guard isModuleEnabled(id: id) else { return }
        let previous = preferredShowInIsland(id: id)
        guard previous != shown else { return }
        defaults.set(shown, forKey: moduleShowInIslandKey(id))
        moduleIslandVisibilityChanged.send(ModuleIslandVisibilityChange(id: id, shown: shown))
        objectWillChange.send()
    }

    public func moduleEnabledKey(_ id: String) -> String {
        Self.storageKey("module.\(id).enabled")
    }

    public func moduleShowInIslandKey(_ id: String) -> String {
        Self.storageKey("module.\(id).showInIsland")
    }

    private static func sanitizedModuleOrder(_ ids: [String]) -> [String] {
        var seen = Set<String>()
        return ids.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    private static func storageKey(_ key: String) -> String {
        "se.golife.morganizer.\(key)"
    }
}

extension SettingsStore: AccessibilitySetupDismissalStoring {}
