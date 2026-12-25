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
        public static let accessibilitySetupDismissed = "accessibilitySetupDismissed"
    }

    let moduleEnabledChanged = PassthroughSubject<ModuleEnabledChange, Never>()
    let moduleIslandVisibilityChanged = PassthroughSubject<ModuleIslandVisibilityChange, Never>()

    @Published public var launchAtLogin: Bool {
        didSet { defaults.set(launchAtLogin, forKey: Self.storageKey(Key.launchAtLogin)) }
    }

    @Published public var showMenuBarItem: Bool {
        didSet { defaults.set(showMenuBarItem, forKey: Self.storageKey(Key.showMenuBarItem)) }
    }

    @Published public var islandStyle: IslandStyle {
        didSet { defaults.set(islandStyle.rawValue, forKey: Self.storageKey(Key.islandStyle)) }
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
        accessibilitySetupDismissed = defaults.bool(forKey: Self.storageKey(Key.accessibilitySetupDismissed))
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

    private static func storageKey(_ key: String) -> String {
        "se.golife.morganizer.\(key)"
    }
}

extension SettingsStore: AccessibilitySetupDismissalStoring {}