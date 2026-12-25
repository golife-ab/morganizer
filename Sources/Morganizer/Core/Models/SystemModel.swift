import AppKit
import SwiftUI
import Observation


// MARK: - System

@MainActor @Observable
final class SystemModel {
    static let shared = SystemModel()
    var volume: Float = 0.5
    var muted = false
    var volumeSupported = true
    var muteSupported = false
    var deviceName = ""
    var deviceID: UInt32 = 0
    var outputs: [AudioOutput] = []
    var audioError: String?
    var brightness: Float = 0.8
    var hasBattery = false
    var batteryLevel = 100
    var charging = false
    var plugged = false

    var batterySymbol: String {
        if plugged && charging { return "battery.100percent.bolt" }
        switch batteryLevel {
        case ..<13: return "battery.0percent"
        case ..<38: return "battery.25percent"
        case ..<63: return "battery.50percent"
        case ..<88: return "battery.75percent"
        default: return "battery.100percent"
        }
    }
}

