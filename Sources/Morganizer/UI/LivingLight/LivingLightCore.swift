import AppKit
import IOKit
import Metal
import QuartzCore
import SwiftUI


extension P {
    static var livingLight: Bool { bool("livingLight", true) }
    static var livingLightPower: Bool { livingLight && bool("livingLightPower", true) }
    static var livingLightWake: Bool { livingLight && bool("livingLightWake", true) }
    static var livingLightMoments: Bool { livingLight && bool("livingLightMoments", true) }
    /// A `WakeStyle`, or "rotate" to take turns.
    static var wakeStyle: String { UserDefaults.standard.string(forKey: "wakeStyle") ?? WakeStyle.silk.rawValue }
}

