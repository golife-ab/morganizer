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
            .morganizerGlass(in: Capsule())
    }
}
