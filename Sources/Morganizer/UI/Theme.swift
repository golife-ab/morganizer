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
        public static let glassTint = Color.black.opacity(0.38)
        public static let glassFill = Color.black.opacity(0.42)
        public static let specularTop = Color.white.opacity(0.18)
        public static let specularBottom = Color.white.opacity(0.03)
        public static let hoverFill = Color.white.opacity(0.10)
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
        public static let compactTop: CGFloat = 8
        public static let compactBottom: CGFloat = 11
        public static let liveTop: CGFloat = 10
        public static let liveBottom: CGFloat = 14
        public static let expandedTop: CGFloat = 14
        public static let expandedBottom: CGFloat = 24
        public static let innerSurface: CGFloat = 16
    }

    public enum Size {
        public static let compactPillHeight: CGFloat = 32
        public static let compactPillMinWidth: CGFloat = 196
        public static let expandedHubWidth: CGFloat = 620
        public static let expandedHubHeight: CGFloat = 280
        public static let iconButton: CGFloat = 28
        public static let panelShadowRadius: CGFloat = 18

        public static var compactPanelSize: NSSize {
            NotchLayout.compactPanelSize(
                for: NotchLayout.ScreenGeometry(frame: CGRect(x: 0, y: 0, width: 1920, height: 1080))
            )
        }
    }

    public static let openSpring = Animation.spring(response: 0.36, dampingFraction: 0.82)
    public static let closeSpring = Animation.spring(response: 0.30, dampingFraction: 0.88)
    public static let liveSpring = Animation.spring(response: 0.34, dampingFraction: 0.86)
    public static let spring = openSpring
    public static let panelCollapseDelay: TimeInterval = 0.42
    public static let hoverEnterDelay: TimeInterval = 0.10
    public static let hoverExitGrace: TimeInterval = 0.48

    public static var specularBorder: LinearGradient {
        LinearGradient(
            colors: [ColorToken.specularTop, ColorToken.specularBottom],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}
