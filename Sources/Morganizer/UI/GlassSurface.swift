import SwiftUI

/// Native Liquid Glass on macOS 26+, with a dark vibrancy fallback on macOS 14–15.
struct MorganizerGlassModifier<S: Shape>: ViewModifier {
    let shape: S
    let tint: Color
    let interactive: Bool

    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content
                .glassEffect(
                    .regular.tint(tint).interactive(interactive),
                    in: shape
                )
        } else {
            content
                .background {
                    shape
                        .fill(.ultraThinMaterial)
                        .overlay(shape.fill(.thinMaterial).opacity(0.35))
                        .overlay(shape.fill(MorganizerTheme.ColorToken.glassFill))
                        .overlay(shape.stroke(MorganizerTheme.specularBorder, lineWidth: 1))
                }
        }
    }
}

extension View {
    func morganizerGlass<S: Shape>(
        in shape: S,
        tint: Color = MorganizerTheme.ColorToken.glassTint,
        interactive: Bool = false
    ) -> some View {
        modifier(MorganizerGlassModifier(shape: shape, tint: tint, interactive: interactive))
            .preferredColorScheme(.dark)
    }

    func morganizerGlassCard(interactive: Bool = false) -> some View {
        morganizerGlass(
            in: RoundedRectangle(cornerRadius: MorganizerTheme.Radius.card, style: .continuous),
            interactive: interactive
        )
    }

    func morganizerGlassRow(interactive: Bool = false) -> some View {
        morganizerGlass(
            in: RoundedRectangle(cornerRadius: MorganizerTheme.Radius.button, style: .continuous),
            interactive: interactive
        )
    }
}

struct GlassSurface<S: Shape, Content: View>: View {
    let shape: S
    var interactive: Bool = false
    @ViewBuilder var content: Content

    var body: some View {
        content
            .morganizerGlass(in: shape, interactive: interactive)
    }
}
