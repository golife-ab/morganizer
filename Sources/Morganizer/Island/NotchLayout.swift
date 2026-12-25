import AppKit

public enum NotchLayout {
    public static let liveWingWidth: CGFloat = 48
    public static let nonNotchCompactWidth: CGFloat = 196
    public static let nonNotchCompactHeight: CGFloat = 32
    public static let compactMinBodyHeight: CGFloat = 32
    public static let notchWidthFallback: CGFloat = 188
    public static let idleHoverSlop: CGFloat = 2
    public static let idleHoverBottomSlop: CGFloat = 1
    public static let dynamicIslandIdleWidth: CGFloat = 126
    public static let dynamicIslandLiveWidth: CGFloat = 196
    public static let dynamicIslandHeight: CGFloat = 32
    public static let dynamicIslandTopMargin: CGFloat = 7
    public static let dynamicIslandHoverSlop: CGFloat = 3
    public static let fallbackMenuBarHeight: CGFloat = 24

    public struct ScreenGeometry {
        public let frame: CGRect
        public let visibleFrame: CGRect
        public let safeAreaTop: CGFloat
        public let auxiliaryTopLeftWidth: CGFloat?
        public let auxiliaryTopRightWidth: CGFloat?

        public init(
            frame: CGRect,
            safeAreaTop: CGFloat = 0,
            auxiliaryTopLeftWidth: CGFloat? = nil,
            auxiliaryTopRightWidth: CGFloat? = nil,
            visibleFrame: CGRect? = nil
        ) {
            self.frame = frame
            self.safeAreaTop = safeAreaTop
            self.auxiliaryTopLeftWidth = auxiliaryTopLeftWidth
            self.auxiliaryTopRightWidth = auxiliaryTopRightWidth
            if let visibleFrame {
                self.visibleFrame = visibleFrame
            } else {
                let inferredMenuBar = safeAreaTop > 0 ? safeAreaTop : NotchLayout.fallbackMenuBarHeight
                self.visibleFrame = CGRect(
                    x: frame.minX,
                    y: frame.minY,
                    width: frame.width,
                    height: max(0, frame.height - inferredMenuBar)
                )
            }
        }

        public init(screen: NSScreen) {
            frame = screen.frame
            visibleFrame = screen.visibleFrame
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

        /// Physical camera notch is present when the top safe area is inset.
        public var hasPhysicalNotch: Bool {
            safeAreaTop > 0
        }

        /// Menu bar thickness from the full frame versus the visible work area.
        /// Zero when the menu bar is hidden, including on an inactive display.
        public var menuBarHeight: CGFloat {
            max(0, frame.maxY - visibleFrame.maxY)
        }
    }

    /// Lightweight screen identity used to keep the island on a stable display.
    public struct ScreenAnchor: Equatable {
        public var hasNotch: Bool
        public var isPrimary: Bool

        public init(hasNotch: Bool, isPrimary: Bool) {
            self.hasNotch = hasNotch
            self.isPrimary = isPrimary
        }
    }

    public static func chromeStyle(
        setting: IslandStyle,
        screen: ScreenGeometry
    ) -> IslandChromeStyle {
        setting.resolved(hasNotch: screen.hasPhysicalNotch)
    }

    /// Height of compact chrome used by Live Activities and expanded clearance.
    public static func compactBodyHeight(
        for screen: ScreenGeometry,
        chrome: IslandChromeStyle = .notch
    ) -> CGFloat {
        if chrome == .dynamicIsland {
            return dynamicIslandHeight
        }
        return screen.isNotchedDisplay ? screen.notchHeight : nonNotchCompactHeight
    }

    /// Collapsed idle chrome with no Live Activity.
    /// Notched screens stay within the hardware notch. Non-notched Notch mode
    /// matches the current menu bar, or collapses to zero when that bar is hidden.
    public static func collapsedIdleHeight(
        for screen: ScreenGeometry,
        chrome: IslandChromeStyle = .notch
    ) -> CGFloat {
        if chrome == .dynamicIsland {
            return dynamicIslandHeight
        }
        if screen.hasPhysicalNotch {
            return screen.notchHeight
        }
        return screen.menuBarHeight
    }

    public static func topMargin(for chrome: IslandChromeStyle) -> CGFloat {
        chrome == .dynamicIsland ? dynamicIslandTopMargin : 0
    }

    /// Visible compact chrome. Idle notched islands match the hardware notch exactly.
    public static func compactVisualSize(
        for screen: ScreenGeometry,
        liveActivity: Bool,
        chrome: IslandChromeStyle = .notch
    ) -> NSSize {
        let height = liveActivity
            ? compactBodyHeight(for: screen, chrome: chrome)
            : collapsedIdleHeight(for: screen, chrome: chrome)
        switch chrome {
        case .dynamicIsland:
            let width = liveActivity ? dynamicIslandLiveWidth : dynamicIslandIdleWidth
            return NSSize(width: width, height: height)
        case .notch:
            if screen.isNotchedDisplay {
                let wings = liveActivity ? 2 * liveWingWidth : 0
                return NSSize(width: screen.notchWidth + wings, height: height)
            }
            let body = liveActivity ? notchWidthFallback + 2 * liveWingWidth : notchWidthFallback
            return NSSize(width: body, height: height)
        }
    }

    /// Window frame for the compact island, including a small idle hover slop.
    public static func compactPanelSize(
        for screen: ScreenGeometry,
        liveActivity: Bool = false,
        chrome: IslandChromeStyle = .notch
    ) -> NSSize {
        let visual = compactVisualSize(for: screen, liveActivity: liveActivity, chrome: chrome)
        if chrome == .dynamicIsland {
            // Side and bottom slop only. A top-flush panel keeps the compact capsule
            // on the same edge after the window jumps to the expanded frame.
            return NSSize(
                width: visual.width + 2 * dynamicIslandHoverSlop,
                height: visual.height + dynamicIslandHoverSlop
            )
        }
        if screen.isNotchedDisplay && !liveActivity {
            return NSSize(
                width: visual.width + 2 * idleHoverSlop,
                height: visual.height + idleHoverBottomSlop
            )
        }
        return visual
    }

    public static func expandedPanelSize(
        for screen: ScreenGeometry,
        chrome: IslandChromeStyle = .notch
    ) -> NSSize {
        let clearance = compactBodyHeight(for: screen, chrome: chrome)
        let width = MorganizerTheme.Size.expandedHubWidth
        let height = clearance + MorganizerTheme.Size.expandedHubHeight
        return NSSize(width: width, height: height)
    }

    /// Positions the island centered on the display. Notch chrome is flush with `screen.frame.maxY`.
    /// Dynamic Island chrome floats `dynamicIslandTopMargin` below the top edge.
    public static func frame(
        for panelSize: NSSize,
        expanded: Bool,
        screen: ScreenGeometry,
        chrome: IslandChromeStyle = .notch
    ) -> NSRect {
        let x = screen.frame.midX - panelSize.width / 2
        let margin = topMargin(for: chrome)
        let y = screen.frame.maxY - panelSize.height - margin
        return NSRect(x: x, y: y, width: panelSize.width, height: panelSize.height)
    }

    public static func metrics(
        for panelSize: NSSize,
        expanded: Bool,
        screen: NSScreen? = NSScreen.main,
        chrome: IslandChromeStyle = .notch
    ) -> NSRect {
        guard let screen else {
            return NSRect(origin: .zero, size: panelSize)
        }
        return frame(
            for: panelSize,
            expanded: expanded,
            screen: ScreenGeometry(screen: screen),
            chrome: chrome
        )
    }

    /// Prefer the notched built-in display, otherwise the primary display.
    /// Keyboard focus (`NSScreen.main`) must not move the island.
    public static func preferredIslandScreenIndex(in screens: [ScreenAnchor]) -> Int? {
        if let index = screens.firstIndex(where: \.hasNotch) {
            return index
        }
        if let index = screens.firstIndex(where: \.isPrimary) {
            return index
        }
        return screens.isEmpty ? nil : 0
    }

    public static func islandScreen(
        screens: [NSScreen] = NSScreen.screens,
        primary: NSScreen? = NSScreen.screens.first
    ) -> NSScreen? {
        let anchors = screens.map { screen in
            ScreenAnchor(
                hasNotch: screen.safeAreaInsets.top > 0,
                isPrimary: screen === primary
            )
        }
        guard let index = preferredIslandScreenIndex(in: anchors) else {
            return primary ?? screens.first
        }
        return screens[index]
    }
}
