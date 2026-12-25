import Foundation

public struct HUDVolumeSnapshot: Equatable, Sendable {
    public var scalar: Float
    public var isMuted: Bool
    public var canControl: Bool

    public init(scalar: Float, isMuted: Bool, canControl: Bool) {
        self.scalar = scalar
        self.isMuted = isMuted
        self.canControl = canControl
    }

    public static let unavailable = HUDVolumeSnapshot(scalar: 0, isMuted: false, canControl: false)

    public var displayPercent: Int {
        Int((scalar.clamped01 * 100).rounded())
    }

    public var effectivePercent: Int {
        isMuted ? 0 : displayPercent
    }
}

public struct HUDBrightnessSnapshot: Equatable, Sendable {
    public var scalar: Float
    public var canControl: Bool

    public init(scalar: Float, canControl: Bool) {
        self.scalar = scalar
        self.canControl = canControl
    }

    public static let unavailable = HUDBrightnessSnapshot(scalar: 0.5, canControl: false)

    public var displayPercent: Int {
        Int((scalar.clamped01 * 100).rounded())
    }
}

private extension Float {
    var clamped01: Float {
        min(1, max(0, self))
    }
}