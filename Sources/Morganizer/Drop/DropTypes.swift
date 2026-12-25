import AppKit
import SwiftUI
import Observation
import CoreBluetooth
import Network
import IOBluetooth
import QuickLookThumbnailing


enum DropMethod: String, Codable, CaseIterable, Identifiable {
    case wifi, bluetooth, bluetoothPush, link, quickShare
    var id: String { rawValue }
    var title: String {
        switch self {
        case .wifi: return "Wi-Fi"
        case .bluetooth: return "Bluetooth"
        case .bluetoothPush: return "Bluetooth file transfer"
        case .link: return "Download link"
        case .quickShare: return "Quick Share"
        }
    }
    var short: String {
        switch self {
        case .wifi: return "Wi-Fi"
        case .bluetooth: return "Bluetooth"
        case .bluetoothPush: return "Bluetooth · slow"
        case .link: return "Link"
        case .quickShare: return "Wi-Fi"
        }
    }
    var symbol: String {
        switch self {
        case .wifi, .quickShare: return "wifi"
        case .bluetooth, .bluetoothPush: return "antenna.radiowaves.left.and.right"
        case .link: return "link"
        }
    }
    /// Goes over the local network, straight to the device.
    var fast: Bool { self == .wifi || self == .quickShare }
}

enum DropPreference: String, CaseIterable, Identifiable {
    case automatic, wifi, bluetooth
    var id: String { rawValue }
    var title: String {
        switch self {
        case .automatic: return "Automatic (fastest)"
        case .wifi: return "Wi-Fi and Ethernet only"
        case .bluetooth: return "Bluetooth only"
        }
    }
}

extension P {
    static var drop: Bool { bool("dropEnabled", true) }
    static var dropAutoDiscover: Bool { bool("dropAutoDiscover", true) }
    static var dropPreference: DropPreference { DropPreference(rawValue: defaults.string(forKey: "dropPreference") ?? "") ?? .automatic }
    static var dropBluetoothPush: Bool { bool("dropBluetoothPush", true) }
    static var dropLink: Bool { bool("dropLink", true) }
    /// The test copy shows how fast the PC asks for data, and can try sending ahead.
    static let testCopy = Bundle.main.bundleIdentifier?.hasSuffix(".test") == true
    /// Where Morganizer keeps its own files. A test copy gets a folder of its own, so it never touches real notes or clipboard history.
    /// Test copies and test programs keep to a folder of their own.
    private static let realApp = Bundle.main.bundleIdentifier == "se.golife.morganizer"
    nonisolated(unsafe) static var supportRoot: URL?   // set by tests
    static func support(_ name: String) -> URL {
        if let supportRoot { return supportRoot.appendingPathComponent(name, isDirectory: true) }
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("\(realApp ? "Morganizer" : "Morganizer Test")/\(name)", isDirectory: true)
    }
    static var dropSendAhead: Bool { testCopy && bool("dropSendAhead", false) }
    static var dropLinkMinutes: Double { double("dropLinkMinutes", 15) }
    static var dropNotify: Bool { bool("dropNotify", true) }
    static var dropKeepHistory: Bool { bool("dropKeepHistory", true) }
}

extension Ink {
    static let drop = Color(red: 0.30, green: 0.62, blue: 1.0)
}

