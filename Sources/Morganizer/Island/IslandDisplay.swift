import AppKit
import CoreGraphics

/// Pure multi-display placement for the island.
/// The host is the active display: the one under the pointer, with hysteresis
/// so tiny edge movements do not jump the island. There is no display-target setting.
public enum IslandDisplay {
    /// Pointer must travel this far into another display before the island moves.
    public static let displaySwitchInset: CGFloat = 12
    /// Horizontal span of the top-center file-drag summon region.
    public static let fileDragTopCenterWidth: CGFloat = 280
    /// Vertical span from the top edge of the file-drag summon region.
    public static let fileDragTopCenterHeight: CGFloat = 56

    /// Lightweight display snapshot used by host selection tests and runtime mapping.
    public struct Screen: Equatable {
        public var frame: CGRect
        public var hasNotch: Bool
        public var isPrimary: Bool
        public var isKeyboardFocus: Bool

        public init(
            frame: CGRect,
            hasNotch: Bool,
            isPrimary: Bool,
            isKeyboardFocus: Bool = false
        ) {
            self.frame = frame
            self.hasNotch = hasNotch
            self.isPrimary = isPrimary
            self.isKeyboardFocus = isKeyboardFocus
        }
    }

    /// Inputs for choosing which display hosts the island.
    public struct HostQuery: Equatable {
        public var pointer: CGPoint
        public var currentHostIndex: Int?
        public var expanded: Bool
        public var fileDragInProgress: Bool

        public init(
            pointer: CGPoint,
            currentHostIndex: Int? = nil,
            expanded: Bool = false,
            fileDragInProgress: Bool = false
        ) {
            self.pointer = pointer
            self.currentHostIndex = currentHostIndex
            self.expanded = expanded
            self.fileDragInProgress = fileDragInProgress
        }
    }

    /// Pointer-move host checks matter only when the island can change displays
    /// or a file drag may summon it. A single display with no drag cannot move.
    public static func shouldReevaluateHostOnPointerMove(
        screenCount: Int,
        fileDragInProgress: Bool
    ) -> Bool {
        fileDragInProgress || screenCount > 1
    }

    /// Index of the display that should host the island.
    ///
    /// Active display is the display containing the pointer. Keyboard focus is
    /// only a fallback when the pointer is not on any display. The island stays
    /// put while expanded, and during a file drag it moves only when the pointer
    /// enters the top center of another display.
    public static func hostScreenIndex(in screens: [Screen], query: HostQuery) -> Int? {
        guard !screens.isEmpty else { return nil }

        let current = validIndex(query.currentHostIndex, count: screens.count)

        if query.fileDragInProgress {
            if let summoned = topCenterScreenIndex(containing: query.pointer, in: screens) {
                return summoned
            }
            if let current {
                return current
            }
            return fallbackIndex(in: screens, pointer: query.pointer)
        }

        if query.expanded, let current {
            return current
        }

        if let current {
            if let destination = clearlyEnteredScreenIndex(
                pointer: query.pointer,
                excluding: current,
                in: screens
            ) {
                return destination
            }
            return current
        }

        if let containing = screenIndex(containing: query.pointer, in: screens) {
            return containing
        }

        return fallbackIndex(in: screens, pointer: query.pointer)
    }

    /// True when `point` is in the top-center band of `frame`.
    public static func isTopCenter(_ point: CGPoint, of frame: CGRect) -> Bool {
        let halfWidth = fileDragTopCenterWidth / 2
        let inHorizontalBand = point.x >= frame.midX - halfWidth && point.x <= frame.midX + halfWidth
        let inVerticalBand = point.y <= frame.maxY && point.y >= frame.maxY - fileDragTopCenterHeight
        let inScreenX = point.x >= frame.minX && point.x <= frame.maxX
        return inHorizontalBand && inVerticalBand && inScreenX
    }

    /// Only the host display presents the island. Inactive displays stay clear.
    public static func presentsIsland(onScreen index: Int, hostIndex: Int?) -> Bool {
        hostIndex == index
    }

    /// How far collapsed idle chrome hangs below the reserved top band.
    /// Non-host displays report zero because they do not draw the island.
    public static func collapsedIdleOverhang(
        on screen: NotchLayout.ScreenGeometry,
        chrome: IslandChromeStyle,
        hostsIsland: Bool
    ) -> CGFloat {
        guard hostsIsland else { return 0 }
        let band = screen.collapsedBandHeight
        guard band > 0 else { return 0 }
        let occupied = NotchLayout.collapsedVisualBottomInset(
            for: screen,
            liveActivity: false,
            chrome: chrome
        )
        return max(0, occupied - band)
    }

    public static func screenIndex(containing point: CGPoint, in screens: [Screen]) -> Int? {
        screens.firstIndex { frameContains($0.frame, point) }
    }

    public static func screens(
        from nsScreens: [NSScreen],
        primary: NSScreen? = NSScreen.screens.first,
        keyboardFocus: NSScreen? = NSScreen.main
    ) -> [Screen] {
        nsScreens.map { screen in
            Screen(
                frame: screen.frame,
                hasNotch: screen.safeAreaInsets.top > 0,
                isPrimary: screen === primary,
                isKeyboardFocus: screen === keyboardFocus
            )
        }
    }

    private static func topCenterScreenIndex(containing point: CGPoint, in screens: [Screen]) -> Int? {
        screens.firstIndex { isTopCenter(point, of: $0.frame) }
    }

    private static func clearlyEnteredScreenIndex(
        pointer: CGPoint,
        excluding current: Int,
        in screens: [Screen]
    ) -> Int? {
        screens.indices.first { index in
            guard index != current else { return false }
            return insetFrame(screens[index].frame).contains(pointer)
                || isTopCenter(pointer, of: screens[index].frame)
        }
    }

    private static func fallbackIndex(in screens: [Screen], pointer: CGPoint) -> Int? {
        if let containing = screenIndex(containing: pointer, in: screens) {
            return containing
        }
        if let index = screens.firstIndex(where: \.isKeyboardFocus) {
            return index
        }
        if let index = screens.firstIndex(where: \.isPrimary) {
            return index
        }
        return 0
    }

    private static func validIndex(_ index: Int?, count: Int) -> Int? {
        guard let index, index >= 0, index < count else { return nil }
        return index
    }

    private static func insetFrame(_ frame: CGRect) -> CGRect {
        let insetX = min(displaySwitchInset, max(0, frame.width / 2 - 1))
        let insetY = min(displaySwitchInset, max(0, frame.height / 2 - 1))
        return frame.insetBy(dx: insetX, dy: insetY)
    }

    /// AppKit frames include the min edge and exclude the max edge.
    private static func frameContains(_ frame: CGRect, _ point: CGPoint) -> Bool {
        point.x >= frame.minX
            && point.x < frame.maxX
            && point.y >= frame.minY
            && point.y < frame.maxY
    }
}
