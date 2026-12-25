import SwiftUI

public struct IconButton: View {
    let systemImage: String
    let accessibilityLabel: String
    let action: () -> Void
    @State private var isHovering = false

    public init(systemImage: String, accessibilityLabel: String, action: @escaping () -> Void) {
        self.systemImage = systemImage
        self.accessibilityLabel = accessibilityLabel
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(isHovering ? 1 : 0.8))
                .frame(width: MorganizerTheme.Size.iconButton, height: MorganizerTheme.Size.iconButton)
                .contentShape(Rectangle())
                .background {
                    Circle()
                        .fill(isHovering ? MorganizerTheme.ColorToken.hoverFill : .clear)
                }
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .accessibilityLabel(accessibilityLabel)
        .help(accessibilityLabel)
        .animation(.easeOut(duration: 0.16), value: isHovering)
    }
}
