import CoreGraphics
import Foundation

/// AppKit display geometry used by window-control calculations.
/// `frame` and `visibleFrame` use AppKit coordinates (origin at the bottom-left of the primary display).
public struct WindowControlScreen: Equatable, Sendable {
    public var frame: CGRect
    public var visibleFrame: CGRect

    public init(frame: CGRect, visibleFrame: CGRect) {
        self.frame = frame
        self.visibleFrame = visibleFrame
    }
}

/// Pure geometry for moving, resizing, and centering windows across displays.
public enum WindowControlGeometry {
    public static let sixteenNineWidth: CGFloat = 16
    public static let sixteenNineHeight: CGFloat = 9

    /// Converts an Accessibility frame (top-left origin of the primary display) into AppKit space.
    public static func appKitFrame(fromAX axFrame: CGRect, primaryMaxY: CGFloat) -> CGRect {
        CGRect(
            x: axFrame.origin.x,
            y: primaryMaxY - axFrame.origin.y - axFrame.height,
            width: axFrame.width,
            height: axFrame.height
        )
    }

    /// Converts an AppKit frame into Accessibility space (top-left origin of the primary display).
    public static func axFrame(fromAppKit appKitFrame: CGRect, primaryMaxY: CGFloat) -> CGRect {
        CGRect(
            x: appKitFrame.origin.x,
            y: primaryMaxY - appKitFrame.maxY,
            width: appKitFrame.width,
            height: appKitFrame.height
        )
    }

    /// Display that owns the window: largest intersection with `frame`, then center-point containment.
    public static func screenIndex(containing windowFrame: CGRect, screens: [WindowControlScreen]) -> Int? {
        guard !screens.isEmpty else { return nil }

        var bestIndex: Int?
        var bestArea: CGFloat = 0
        for (index, screen) in screens.enumerated() {
            let area = intersectionArea(windowFrame, screen.frame)
            if area > bestArea {
                bestArea = area
                bestIndex = index
            }
        }
        if let bestIndex, bestArea > 0 {
            return bestIndex
        }

        let center = CGPoint(x: windowFrame.midX, y: windowFrame.midY)
        if let index = screens.firstIndex(where: { $0.frame.contains(center) }) {
            return index
        }
        return 0
    }

    public static func nextScreenIndex(after index: Int, count: Int) -> Int? {
        guard count > 1, index >= 0, index < count else { return nil }
        return (index + 1) % count
    }

    /// Maps `frame` from `sourceVisible` into `targetVisible`, preserving relative origin and size when possible.
    public static func mappedFrame(
        _ frame: CGRect,
        from sourceVisible: CGRect,
        to targetVisible: CGRect
    ) -> CGRect {
        let width = min(max(frame.width, 0), max(targetVisible.width, 0))
        let height = min(max(frame.height, 0), max(targetVisible.height, 0))
        let relativeX = sourceVisible.width > 0 ? (frame.minX - sourceVisible.minX) / sourceVisible.width : 0
        let relativeY = sourceVisible.height > 0 ? (frame.minY - sourceVisible.minY) / sourceVisible.height : 0
        let mapped = CGRect(
            x: targetVisible.minX + relativeX * targetVisible.width,
            y: targetVisible.minY + relativeY * targetVisible.height,
            width: width,
            height: height
        )
        return clamped(mapped, inside: targetVisible, resizeIfNeeded: true)
    }

    /// AppKit frame after moving to the next display, or `nil` when there is nothing to do.
    public static func frameMovedToNextDisplay(
        windowFrame: CGRect,
        screens: [WindowControlScreen]
    ) -> CGRect? {
        guard screens.count > 1 else { return nil }
        guard let sourceIndex = screenIndex(containing: windowFrame, screens: screens) else { return nil }
        guard let targetIndex = nextScreenIndex(after: sourceIndex, count: screens.count) else { return nil }
        return mappedFrame(
            windowFrame,
            from: screens[sourceIndex].visibleFrame,
            to: screens[targetIndex].visibleFrame
        )
    }

    /// Forces 16:9 from the current size, preserving center and clamping into `visibleFrame`.
    public static func sixteenNineFrame(windowFrame: CGRect, visibleFrame: CGRect) -> CGRect {
        var newHeight = min(windowFrame.height, visibleFrame.height)
        var newWidth = (newHeight * sixteenNineWidth / sixteenNineHeight).rounded()
        if newWidth > visibleFrame.width {
            newWidth = visibleFrame.width
            newHeight = (newWidth * sixteenNineHeight / sixteenNineWidth).rounded()
        }
        let centered = CGRect(
            x: windowFrame.midX - newWidth / 2,
            y: windowFrame.midY - newHeight / 2,
            width: newWidth,
            height: newHeight
        )
        return clamped(centered, inside: visibleFrame, resizeIfNeeded: true)
    }

    /// Centers the window in `visibleFrame`, keeping size and clamping so it stays inside.
    public static func centeredFrame(windowFrame: CGRect, visibleFrame: CGRect) -> CGRect {
        let centered = CGRect(
            x: visibleFrame.midX - windowFrame.width / 2,
            y: visibleFrame.midY - windowFrame.height / 2,
            width: windowFrame.width,
            height: windowFrame.height
        )
        return clamped(centered, inside: visibleFrame, resizeIfNeeded: false)
    }

    public static func visibleFrame(
        for windowFrame: CGRect,
        screens: [WindowControlScreen]
    ) -> CGRect? {
        guard let index = screenIndex(containing: windowFrame, screens: screens) else { return nil }
        return screens[index].visibleFrame
    }

    /// Clamps origin so the window stays inside `bounds`. Optionally shrinks oversized windows.
    public static func clamped(
        _ frame: CGRect,
        inside bounds: CGRect,
        resizeIfNeeded: Bool
    ) -> CGRect {
        var result = frame
        if resizeIfNeeded {
            result.size.width = min(max(result.width, 0), max(bounds.width, 0))
            result.size.height = min(max(result.height, 0), max(bounds.height, 0))
        }

        if result.width <= bounds.width {
            result.origin.x = min(max(result.minX, bounds.minX), bounds.maxX - result.width)
        } else {
            result.origin.x = bounds.minX
        }

        if result.height <= bounds.height {
            result.origin.y = min(max(result.minY, bounds.minY), bounds.maxY - result.height)
        } else {
            // Keep the top edge at the visible top so the window does not cover the menu bar.
            result.origin.y = bounds.maxY - result.height
        }
        return result
    }

    private static func intersectionArea(_ lhs: CGRect, _ rhs: CGRect) -> CGFloat {
        let intersection = lhs.intersection(rhs)
        guard !intersection.isNull, !intersection.isInfinite else { return 0 }
        return max(0, intersection.width) * max(0, intersection.height)
    }
}
