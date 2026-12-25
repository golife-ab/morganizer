// Morganizer models. Each area of the app owns a small @Observable model, so a
// view re-renders only when a value it actually reads changes.

import AppKit
import SwiftUI
import Observation

// MARK: - Preferences
// MARK: - Preferences

enum P {
    static let defaults = UserDefaults.standard
    static func bool(_ k: String, _ d: Bool) -> Bool { defaults.object(forKey: k) == nil ? d : defaults.bool(forKey: k) }
    static func double(_ k: String, _ d: Double) -> Double { defaults.object(forKey: k) == nil ? d : defaults.double(forKey: k) }
    static func set(_ v: Any?, _ k: String) { defaults.set(v, forKey: k) }
    static var hoverExpand: Bool { bool("hoverExpand", true) }
    static var hudVolume: Bool { bool("hudVolume", true) }
    static var hudBrightness: Bool { bool("hudBrightness", true) }
    static var hudBattery: Bool { bool("hudBattery", true) }
    static var gestures: Bool { bool("gestures", true) }
    static var showCalendar: Bool { bool("showCalendar", true) }
    static var idleMeeting: Bool { bool("idleMeeting", true) }
    static var trackPeek: Bool { bool("trackPeek", true) }
    static var idleClock: Bool { bool("idleClock", false) }
    static var launchAtLogin: Bool { bool("launchAtLogin", false) }
    static var lockCard: Bool { bool("lockCards", true) }
    static var lockTitles: Bool { bool("lockTitles", true) }
    static var haptics: Bool { bool("haptics", true) }
    static var alwaysVisible: Bool { bool("alwaysVisible", false) }
    static var preferredDisplay: String { defaults.string(forKey: "preferredDisplay") ?? "automatic" }
    static var style: IslandStyle { IslandStyle(rawValue: defaults.string(forKey: "islandStyle") ?? "") ?? .notch }
    static var compactIsland: Bool { bool("compactIsland", false) }
    static var bluetooth: Bool { bool("bluetoothCards", true) }
    static var clipboard: Bool { bool("clipboardHistory", true) }
    static var autoPrivacyShare: Bool { bool("autoPrivacyShare", true) }
    static var autoPrivacyCamera: Bool { bool("autoPrivacyCamera", false) }
    static var autoPrivacyMirror: Bool { bool("autoPrivacyMirror", true) }
    static var iphoneActivities: Bool { bool("iphoneActivities", true) }
}

