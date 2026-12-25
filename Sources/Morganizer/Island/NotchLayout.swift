import AppKit

public enum NotchLayout {
    public static let wingWidth: CGFloat = 88
    public static let nonNotchCompactWidth: CGFloat = 240
    public static let compactMinBodyHeight: CGFloat = 34
    public static let notchWidthFallback: CGFloat = 188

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
        max(screen.notchHeight, compactMinBodyHeight)
    }

    public static func compactPanelSize(for screen: ScreenGeometry) -> NSSize {
        let height = compactBodyHeight(for: screen)
        if screen.isNotchedDisplay {
            let width = screen.notchWidth + 2 * wingWidth
            return NSSize(width: width, height: height)
        }
        return NSSize(width: nonNotchCompactWidth, height: height)
    }

    public static func expandedPanelSize(for screen: ScreenGeometry) -> NSSize {
        let clearance = max(screen.notchHeight, compactMinBodyHeight)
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