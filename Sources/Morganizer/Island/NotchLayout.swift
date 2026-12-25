import AppKit

public enum NotchLayout {
    public static let liveWingWidth: CGFloat = 48
    public static let nonNotchCompactWidth: CGFloat = 196
    public static let nonNotchCompactHeight: CGFloat = 32
    public static let compactMinBodyHeight: CGFloat = 32
    public static let notchWidthFallback: CGFloat = 188
    public static let idleHoverSlop: CGFloat = 2
    public static let idleHoverBottomSlop: CGFloat = 1

    public struct ScreenGeometry {
        public let frame: CGRect
        public let safeAreaTop: CGFloat
        public let auxiliaryTopLeftWidth: CGFloat?
        public let auxiliaryTopRightWidth: CGFloat?

        public init(
            frame: CGRect,
            safeAreaTop: CGFloat = 0,
            auxiliaryTopLeftWidth: CGFloat? = nil,
            auxiliaryTopRightWidth: CGFloat? = nil
        ) {
            self.frame = frame
            self.safeAreaTop = safeAreaTop
            self.auxiliaryTopLeftWidth = auxiliaryTopLeftWidth
            self.auxiliaryTopRightWidth = auxiliaryTopRightWidth
        }

        public init(screen: NSScreen) {
            frame = screen.frame
            safeAreaTop = screen.safeAreaInsets.top
            if screen.safeAreaInsets.top > 0 {
                auxiliaryTopLeftWidth = screen.auxiliaryTopLeftArea?.width
                auxiliaryTopRightWidth = screen.auxiliaryTopRightArea?.width
            } else {
                auxiliaryTopLeftWidth = nil
                auxiliaryTopRightWidth = nil
            }
        }

        /// Matches `screen.safeAreaInsets.top` (0 on non-notch displays).
        public var notchHeight: CGFloat {
            safeAreaTop
        }

        public var notchWidth: CGFloat {
            guard safeAreaTop > 0 else { return 0 }
            if let left = auxiliaryTopLeftWidth, let right = auxiliaryTopRightWidth {
                return max(0, frame.width - left - right)
            }
            return NotchLayout.notchWidthFallback
        }

        public var isNotchedDisplay: Bool {
            notchWidth > 0
        }
    }

    public static func compactBodyHeight(for screen: ScreenGeometry) -> CGFloat {
        screen.isNotchedDisplay ? screen.notchHeight : nonNotchCompactHeight
    }

    /// Visible compact chrome. Idle notched islands match the hardware notch exactly.
    public static func compactVisualSize(
        for screen: ScreenGeometry,
        liveActivity: Bool
    ) -> NSSize {
        let height = compactBodyHeight(for: screen)
        if screen.isNotchedDisplay {
            let wings = liveActivity ? 2 * liveWingWidth : 0
            return NSSize(width: screen.notchWidth + wings, height: height)
        }
        return NSSize(width: nonNotchCompactWidth, height: height)
    }

    /// Window frame for the compact island, including a small idle hover slop on notched displays.
    public static func compactPanelSize(
        for screen: ScreenGeometry,
        liveActivity: Bool = false
    ) -> NSSize {
        let visual = compactVisualSize(for: screen, liveActivity: liveActivity)
        if screen.isNotchedDisplay && !liveActivity {
            return NSSize(
                width: visual.width + 2 * idleHoverSlop,
                height: visual.height + idleHoverBottomSlop
            )
        }
        return visual
    }

    public static func expandedPanelSize(for screen: ScreenGeometry) -> NSSize {
        let clearance = compactBodyHeight(for: screen)
        let width = MorganizerTheme.Size.expandedHubWidth
        let height = clearance + MorganizerTheme.Size.expandedHubHeight
        return NSSize(width: width, height: height)
    }

    /// Positions the island centered on the display top edge (`screen.frame.maxY`).
    public static func frame(
        for panelSize: NSSize,
        expanded: Bool,
        screen: ScreenGeometry
    ) -> NSRect {
        let nudge: CGFloat = 0
        let x = screen.frame.midX - panelSize.width / 2
        let y = screen.frame.maxY - panelSize.height - nudge
        return NSRect(x: x, y: y, width: panelSize.width, height: panelSize.height)
    }

    public static func metrics(
        for panelSize: NSSize,
        expanded: Bool,
        screen: NSScreen? = NSScreen.main
    ) -> NSRect {
        guard let screen else {
            return NSRect(origin: .zero, size: panelSize)
        }
        return frame(for: panelSize, expanded: expanded, screen: ScreenGeometry(screen: screen))
    }
}
