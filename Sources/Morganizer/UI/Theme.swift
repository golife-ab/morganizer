import SwiftUI

public enum MorganizerTheme {
    public enum ColorToken {
        public static let pillBackground = Color(white: 0.08)
        public static let pillStroke = Color.white.opacity(0.12)
        public static let hubBackground = Color(white: 0.06)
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
    }

    public enum Size {
        public static let compactPillHeight: CGFloat = 36
        public static let compactPillMinWidth: CGFloat = 120
        public static let expandedHubWidth: CGFloat = 380
        public static let expandedHubHeight: CGFloat = 220
        public static let iconButton: CGFloat = 28
        public static let panelShadowRadius: CGFloat = 12

        public static var compactPanelSize: NSSize {
            let padding = Spacing.sm * 2
            let shadow = panelShadowRadius * 2
            return NSSize(
                width: compactPillMinWidth + padding + shadow,
                height: compactPillHeight + padding + shadow
            )
        }
    }

    public static let spring = Animation.spring(response: 0.38, dampingFraction: 0.82)
}