import AppKit

public enum NotchLayout {
    public struct ScreenGeometry {
        public let frame: CGRect

        public init(frame: CGRect) {
            self.frame = frame
        }

        public init(screen: NSScreen) {
            frame = screen.frame
        }
    }

    /// Positions the island centered on the display top edge (`screen.frame.maxY`).
    public static func frame(
        for panelSize: NSSize,
        expanded: Bool,
        screen: ScreenGeometry
    ) -> NSRect {
        let nudge: CGFloat = expanded ? 0 : 4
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