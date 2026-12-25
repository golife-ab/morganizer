import SwiftUI

/// Only the shell samples the backdrop. Interior surfaces share that blur.
struct MorganizerGlassModifier<S: Shape>: ViewModifier {
    let shape: S
    let tint: Color
    let interactive: Bool
    @Environment(\.displayScale) private var displayScale
    @State private var hovering = false

    func body(content: Content) -> some View {
        let surface = content
            .background {
                shape.fill(tint)
                    .overlay(shape.fill(.white.opacity(hovering ? 0.05 : 0)))
            }
            .overlay {
                shape.stroke(.white.opacity(0.10), lineWidth: 1 / displayScale)
                    .allowsHitTesting(false)
            }
        if interactive {
            surface
                .onHover { hovering = $0 }
                .animation(.easeOut(duration: 0.16), value: hovering)
        } else {
            surface
        }
    }
}

extension View {
    func morganizerGlass<S: Shape>(
        in shape: S,
        tint: Color = MorganizerTheme.ColorToken.islandInnerSurface,
        interactive: Bool = false
    ) -> some View {
        modifier(MorganizerGlassModifier(shape: shape, tint: tint, interactive: interactive))
    }

    func morganizerGlassCard(interactive: Bool = false) -> some View {
        morganizerGlass(
            in: RoundedRectangle(cornerRadius: MorganizerTheme.Radius.card, style: .continuous),
            interactive: interactive
        )
    }

    func morganizerGlassRow(interactive: Bool = false) -> some View {
        morganizerGlassCard(interactive: interactive)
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
