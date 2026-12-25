import AppKit
import SwiftUI

public enum MorganizerTheme {
    public enum ColorToken {
        public static let pillBackground = Color(white: 0.08)
        public static let pillStroke = Color.white.opacity(0.12)
        public static let hubBackground = Color.black
        public static let hubRim = Color.white.opacity(0.12)
        public static let islandInnerSurface = Color.white.opacity(0.05)
        public static let accent = Color(red: 0.35, green: 0.62, blue: 1.0)
        public static let secondaryText = Color.white.opacity(0.82)
        public static let tabSelected = Color.white.opacity(0.14)
        public static let glassTint = Color.black.opacity(0.16)
        public static let specularTop = Color.white.opacity(0.38)
        public static let specularBottom = Color.white.opacity(0.08)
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
        public static let expandedBottom: CGFloat = 32
        public static let innerSurface: CGFloat = 16
    }

    public enum Size {
        public static let compactPillHeight: CGFloat = 32
        public static let compactPillMinWidth: CGFloat = 196
        public static let expandedHubWidth: CGFloat = 636
        public static let expandedHubHeight: CGFloat = 236
        public static let iconButton: CGFloat = 28

        public static var compactPanelSize: NSSize {
            let screen = NotchLayout.ScreenGeometry(frame: CGRect(x: 0, y: 0, width: 1920, height: 1080))
            return NotchLayout.compactPanelSize(
                for: screen,
                chrome: NotchLayout.chromeStyle(setting: .automatic, screen: screen)
            )
        }
    }

    // Keep the animated silhouette within the top-anchored panel, even at peak velocity.
    public static let openSpring = Animation.spring(response: 0.39, dampingFraction: 0.92)
    public static let closeSpring = Animation.spring(response: 0.24, dampingFraction: 0.94)
    public static let liveSpring = Animation.spring(response: 0.34, dampingFraction: 0.9)
    public static let spring = openSpring
    public static let panelCollapseDelay: TimeInterval = 0.42
    public static let hoverEnterDelay: TimeInterval = 0.16
    public static let hoverExitGrace: TimeInterval = 0.15

    public static var dynamicIslandRim: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: Color.white.opacity(0.16), location: 0),
                .init(color: ColorToken.hubRim, location: 1)
            ],
            startPoint: .top, endPoint: .bottom
        )
    }

    public static var hubBorder: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: .clear, location: 0.18),
                .init(color: ColorToken.hubRim, location: 0.85)
            ],
            startPoint: .top, endPoint: .bottom
        )
    }

    public static var specularBorder: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: ColorToken.specularTop, location: 0),
                .init(color: ColorToken.specularBottom, location: 0.62),
                .init(color: .white.opacity(0.24), location: 1)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}
