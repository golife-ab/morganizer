import AppKit
import SwiftUI
import UniformTypeIdentifiers


struct IslandRoot: View {
    var body: some View {
        IslandView()
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .environment(\.colorScheme, .dark)
    }
}

struct IslandView: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let model = IslandModel.shared
        let mode = model.displayMode
        let size = model.targetSize
        let shape = IslandShape(flare: model.flare, radius: model.cornerRadius)
        let anim = Motion.pick(mode == .compact ? Motion.shrink : Motion.grow)

        ZStack(alignment: .top) {
            switch mode {
            case .compact: CompactContent().transition(.materialize)
            case .peek: PeekContent().transition(.materialize)
            case .expanded: ExpandedContent().transition(.materialize)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .top)
        .background { surface(shape, mode: mode) }
        .clipShape(shape)
        .overlay { rim(shape, mode: mode) }
        .shadow(color: .black.opacity(shadowOpacity(mode)), radius: mode == .compact ? 8 : 26, y: mode == .compact ? 3 : 12)
        .scaleEffect(model.hovering && mode == .compact && !Motion.reduceMotion ? 1.06 : 1, anchor: .top)
        .offset(x: model.nudge)
        .padding(.top, model.topInset)
        .contentShape(shape)
        .onTapGesture { if mode != .expanded { IslandController.shared?.expand(pinned: true) } }
        .onDrop(of: DroppedFiles.types, delegate: IslandDropDelegate(width: size.width))
        .animation(anim, value: size)
        .animation(anim, value: mode)
        .animation(anim, value: model.topInset)
        .animation(Motion.pick(Motion.snappy), value: model.hovering)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Morganizer island")
    }

    private func shadowOpacity(_ mode: IslandMode) -> Double {
        if mode != .compact { return 0.42 }
        return IslandModel.shared.style == .floating ? 0.28 : 0
    }

    @ViewBuilder private func surface(_ shape: IslandShape, mode: IslandMode) -> some View {
        let style = IslandModel.shared.style
        if style == .notch || (style == .glass && mode == .compact) || reduceTransparency {
            shape.fill(Color.black)
        } else {
            ZStack(alignment: .top) {
                BlackGlass(shape: shape, density: mode == .compact ? 0.78 : 0.66)
                // In the glass style the top stays black so it melts into the notch.
                if style == .glass {
                    LinearGradient(colors: [.black, .black.opacity(0)], startPoint: .top, endPoint: .bottom)
                        .frame(height: IslandModel.shared.geometry.barHeight + 18)
                }
            }
        }
    }

    @ViewBuilder private func rim(_ shape: IslandShape, mode: IslandMode) -> some View {
        let style = IslandModel.shared.style
        if IslandModel.shared.dropTargeted {
            shape.stroke(Color.white.opacity(0.55), lineWidth: 1.5)
        } else if style == .notch {
            shape.stroke(Color.white.opacity(mode == .compact ? 0 : 0.07), lineWidth: 0.5)
        } else if !(style == .glass && mode == .compact) {
            shape.stroke(LinearGradient(colors: [Color.white.opacity(style == .glass ? 0.04 : 0.28), Color.white.opacity(0.1), Color.white.opacity(0.03)], startPoint: .top, endPoint: .bottom), lineWidth: 0.8)
        }
    }
}

