import AppKit
import IOKit
import Metal
import QuartzCore
import SwiftUI


// MARK: - Timing

/// How the desktop comes back on wake or unlock.
enum WakeStyle: String, CaseIterable {
    case silk, ripple, sunrise
    var name: String { switch self { case .silk: "Silk"; case .ripple: "Ripple"; case .sunrise: "Sunrise" } }
    var index: Float { Float(Self.allCases.firstIndex(of: self)!) }
}

/// What each reaction looks like at a moment in time. No state, so tests can
/// step through it.
enum LightScore {
    enum Reaction: Equatable {
        case plugIn, unplug, wake(WakeStyle), glow(warm: Bool)
        var isWake: Bool { if case .wake = self { true } else { false } }
    }

    /// When the light reaches the island and the battery should appear.
    static let arrival = 0.5

    static func duration(_ r: Reaction) -> Double {
        switch r {
        case .plugIn: 1.45
        case .unplug: 0.9
        case .wake(.silk): 1.25
        case .wake(.ripple): 1.15
        case .wake(.sunrise): 1.35
        case .glow: 0.9
        }
    }

    /// How far the light travels: up the side, round the corner, to the island.
    static func railLength(_ u: LightUniforms) -> Float {
        let toIsland = u.side == ChargerSide.right.rawValue ? u.W - u.pillX : u.pillX
        return u.H - 26 + 1.5708 * 26 + max(0, toIsland - u.pillW / 2 - 26)
    }

    static func ramp(_ a: Double, _ b: Double, _ x: Double) -> Float {
        let k = min(max((x - a) / (b - a), 0), 1); return Float(k * k * (3 - 2 * k))
    }

    static func apply(_ r: Reaction, at t: Double, to u: inout LightUniforms) {
        u.t = Float(t)
        switch r {
        case .plugIn:
            // Gathers speed, as if the island is pulling it in, then the tail follows it through.
            u.plug = railLength(u) * Float(pow(min(t / arrival, 1), 1.5))
            u.tail = 420 - 360 * ramp(arrival - 0.05, arrival + 0.3, t)
            u.plugA = ramp(0, 0.06, t) * (1 - ramp(arrival + 0.05, arrival + 0.4, t))
            let k = min(max((t - arrival) / 0.6, 0), 1)
            u.hit = Float(1 - pow(1 - k, 2.6))
            u.hitA = t < arrival ? 0 : Float(pow(1 - k, 1.6))
            u.halo = ramp(arrival - 0.04, arrival + 0.08, t) * (1 - ramp(0.85, 1.42, t))
        case .unplug:
            let k = min(t / 0.5, 1)
            u.unplug = railLength(u) * Float(1 - pow(k, 1.7) * 0.99)
            u.tail = 190
            u.unplugA = ramp(0, 0.04, t) * (1 - ramp(0.4, 0.6, t))
            u.warm = 1 - ramp(0.45, 0.88, t)
            u.halo = 0.7 * (1 - ramp(0, 0.28, t))
        case .wake(let style):
            u.wakeOn = 1; u.style = style.index
            let k = min(t / (duration(r) - 0.2), 1)
            switch style {
            case .silk: u.wake = Float(1 - pow(1 - k, 2.3))
            case .ripple: u.wake = Float(0.35 * k + 0.65 * k * k * (3 - 2 * k))
            case .sunrise: u.wake = Float(1 - pow(1 - pow(k, 1.25), 1.9))
            }
            // The island catches the last of the silk, throws the ripple, meets the sun.
            let peak = style == .ripple ? 0.06 : duration(r) - 0.36
            u.halo = ramp(peak - 0.05, peak + 0.08, t) * (1 - ramp(peak + 0.08, peak + 0.34, t)) * 0.9
        case .glow(let warm):
            u.warm = warm ? 1 : 0
            u.halo = ramp(0, 0.3, t) * (1 - ramp(0.4, 0.88, t)) * 0.8
        }
    }
}

