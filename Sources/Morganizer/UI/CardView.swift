import SwiftUI

public struct CardView<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        content
            .padding(MorganizerTheme.Spacing.lg)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: MorganizerTheme.Radius.card, style: .continuous)
                    .fill(MorganizerTheme.ColorToken.hubBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: MorganizerTheme.Radius.card, style: .continuous)
                            .stroke(MorganizerTheme.ColorToken.pillStroke, lineWidth: 1)
                    )
            )
    }
}