import SwiftUI

public struct PillView<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        content
            .padding(.horizontal, MorganizerTheme.Spacing.md)
            .frame(minWidth: MorganizerTheme.Size.compactPillMinWidth)
            .frame(height: MorganizerTheme.Size.compactPillHeight)
            .background(
                Capsule()
                    .fill(MorganizerTheme.ColorToken.pillBackground)
                    .overlay(Capsule().stroke(MorganizerTheme.ColorToken.pillStroke, lineWidth: 1))
            )
            .shadow(color: .black.opacity(0.35), radius: 12, y: 6)
    }
}