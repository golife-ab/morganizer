import AppKit
import SwiftUI

public enum MorganizerTheme {
    public enum ColorToken {
        public static let pillBackground = Color(white: 0.08)
        public static let pillStroke = Color.white.opacity(0.12)
        public static let hubBackground = Color(white: 0.06)
        public static let islandInnerSurface = Color.white.opacity(0.05)
        public static let accent = Color(red: 0.35, green: 0.62, blue: 1.0)
        public static let secondaryText = Color.white.opacity(0.65)
        public static let tabSelected = Color.white.opacity(0.14)
    }

    public enum Spacing {
        public static let xxs: CGFloat = 4
        public static let xs: CGFloat = 6
        public static let sm: CGFloat = 8
        public static let md: CGFloat = 12
        public static let lg: CGFloat = 16
        public static let xl: CGFloat = 24
    }

    public enum Radius {
        public static let card: CGFloat = 14
        public static let button: CGFloat = 10
        public static let compactBottom: CGFloat = 14
        public static let expandedBottom: CGFloat = 24
        public static let innerSurface: CGFloat = 16
    }

    public enum Size {
        public static let compactPillHeight: CGFloat = 34
        public static let compactPillMinWidth: CGFloat = 240
        public static let expandedHubWidth: CGFloat = 570
        public static let expandedHubHeight: CGFloat = 280
        public static let iconButton: CGFloat = 28
        public static let panelShadowRadius: CGFloat = 12

        public static var compactPanelSize: NSSize {
            NotchLayout.compactPanelSize(
                for: NotchLayout.ScreenGeometry(frame: CGRect(x: 0, y: 0, width: 1920, height: 1080))
            )
        }
    }

    public static let spring = Animation.spring(response: 0.38, dampingFraction: 0.82)
    public static let panelCollapseDelay: TimeInterval = 0.32
    public static let hoverEnterDelay: TimeInterval = 0.12
    public static let hoverExitGrace: TimeInterval = 0.28
}