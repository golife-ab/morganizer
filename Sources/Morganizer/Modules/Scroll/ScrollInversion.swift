import Foundation

/// Mockable snapshot of a scroll-wheel `CGEvent`. Tests never need a live event tap.
public struct ScrollWheelMetadata: Equatable {
    public var isContinuous: Bool
    public var scrollPhase: Int64
    public var momentumPhase: Int64
    public var deltaAxis1: Int64
    public var pointDeltaAxis1: Int64
    public var fixedPtDeltaAxis1: Double

    public init(
        isContinuous: Bool,
        scrollPhase: Int64 = 0,
        momentumPhase: Int64 = 0,
        deltaAxis1: Int64,
        pointDeltaAxis1: Int64,
        fixedPtDeltaAxis1: Double
    ) {
        self.isContinuous = isContinuous
        self.scrollPhase = scrollPhase
        self.momentumPhase = momentumPhase
        self.deltaAxis1 = deltaAxis1
        self.pointDeltaAxis1 = pointDeltaAxis1
        self.fixedPtDeltaAxis1 = fixedPtDeltaAxis1
    }
}

public enum ScrollDeviceKind: Equatable {
    /// Discrete, line-based wheel ticks from a mouse (or similar notched scroller).
    case mouseWheel
    /// Pixel-based or phased scrolling from a trackpad or other gesture surface.
    case trackpadOrGesture
}

/// Pure classification and vertical-delta inversion for mouse-wheel events.
public enum MouseScrollInversion {
    /// Apple documents `scrollWheelEventIsContinuous` as zero for line-based wheel
    /// data and non-zero for pixel-based continuous data (trackpad and similar).
    /// Gesture phase fields are an extra guard so trackpad events stay untouched.
    public static func classify(_ metadata: ScrollWheelMetadata) -> ScrollDeviceKind {
        if metadata.isContinuous || metadata.scrollPhase != 0 || metadata.momentumPhase != 0 {
            return .trackpadOrGesture
        }
        return .mouseWheel
    }

    public static func invertedVertical(_ metadata: ScrollWheelMetadata) -> ScrollWheelMetadata {
        var next = metadata
        next.deltaAxis1 = negate(metadata.deltaAxis1)
        next.pointDeltaAxis1 = negate(metadata.pointDeltaAxis1)
        next.fixedPtDeltaAxis1 = -metadata.fixedPtDeltaAxis1
        return next
    }

    /// When inversion is off, or the event is not a mouse wheel, deltas pass through.
    /// Horizontal axis 2 is out of scope and is never modified here.
    public static func transform(
        _ metadata: ScrollWheelMetadata,
        invertEnabled: Bool
    ) -> ScrollWheelMetadata {
        guard invertEnabled, classify(metadata) == .mouseWheel else {
            return metadata
        }
        return invertedVertical(metadata)
    }

    public static func negate(_ value: Int64) -> Int64 {
        value == .min ? .max : -value
    }
}
