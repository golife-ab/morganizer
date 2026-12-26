import SwiftUI

/// Single chrome shape for compact and expanded island (top flush at y = 0).
struct NotchShape: Shape {
    var topCornerRadius: CGFloat
    var bottomCornerRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topCornerRadius, bottomCornerRadius) }
        set {
            topCornerRadius = newValue.first
            bottomCornerRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let topRadius = min(max(0, topCornerRadius), rect.width / 4, rect.height / 2)
        let bottomRadius = min(max(0, bottomCornerRadius), rect.width / 4, rect.height / 2)

        var path = Path()
        path.move(to: .zero)
        path.addQuadCurve(
            to: CGPoint(x: topRadius, y: topRadius),
            control: CGPoint(x: topRadius, y: 0)
        )
        path.addLine(to: CGPoint(x: topRadius, y: rect.maxY - bottomRadius))
        path.addQuadCurve(
            to: CGPoint(x: topRadius + bottomRadius, y: rect.maxY),
            control: CGPoint(x: topRadius, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - topRadius - bottomRadius, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - topRadius, y: rect.maxY - bottomRadius),
            control: CGPoint(x: rect.maxX - topRadius, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - topRadius, y: topRadius))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: 0),
            control: CGPoint(x: rect.maxX - topRadius, y: 0)
        )
        path.closeSubpath()
        return path
    }
}

/// Continuous capsule / rounded island used when chrome floats below the top edge.
struct DynamicIslandShape: Shape {
    var cornerRadius: CGFloat

    var animatableData: CGFloat {
        get { cornerRadius }
        set { cornerRadius = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let radius = min(max(0, cornerRadius), min(rect.width, rect.height) / 2)
        return RoundedRectangle(cornerRadius: radius, style: .continuous).path(in: rect)
    }
}

struct IslandChrome<Content: View>: View {
    let chrome: IslandChromeStyle
    let expanded: Bool
    let liveActivity: Bool
    let seamlessIdle: Bool
    @ViewBuilder let content: Content

    var body: some View {
        if chrome == .dynamicIsland {
            DynamicIslandChrome(expanded: expanded) {
                content
            }
        } else {
            NotchChrome(
                expanded: expanded,
                liveActivity: liveActivity,
                seamlessIdle: seamlessIdle
            ) {
                content
            }
        }
    }
}

struct DynamicIslandChrome<Content: View>: View {
    let expanded: Bool
    @ViewBuilder let content: Content
    @Environment(\.displayScale) private var displayScale

    private var cornerRadius: CGFloat {
        if expanded { return MorganizerTheme.Radius.expandedBottom }
        return NotchLayout.dynamicIslandHeight / 2
    }

    var body: some View {
        let shape = DynamicIslandShape(cornerRadius: cornerRadius)
        let border = expanded ? MorganizerTheme.hubBorder : MorganizerTheme.dynamicIslandRim
        MorganizerTheme.ColorToken.hubBackground
            .overlay(alignment: .center) { content }
            .overlay {
                shape.stroke(border, lineWidth: 2 / displayScale)
                    .allowsHitTesting(false)
            }
            .clipShape(shape)
            .compositingGroup()
    }
}

struct NotchChrome<Content: View>: View {
    let expanded: Bool
    let liveActivity: Bool
    let seamlessIdle: Bool
    @ViewBuilder let content: Content
    @Environment(\.displayScale) private var displayScale

    private var topCornerRadius: CGFloat {
        if seamlessIdle { return 0 }
        if expanded { return MorganizerTheme.Radius.expandedTop }
        if liveActivity { return MorganizerTheme.Radius.liveTop }
        return MorganizerTheme.Radius.compactTop
    }

    private var bottomCornerRadius: CGFloat {
        if expanded { return MorganizerTheme.Radius.expandedBottom }
        if liveActivity { return MorganizerTheme.Radius.liveBottom }
        return MorganizerTheme.Radius.compactBottom
    }

    var body: some View {
        let shape = NotchShape(topCornerRadius: topCornerRadius, bottomCornerRadius: bottomCornerRadius)
        // The panel drives the silhouette. Neither the outgoing nor incoming content
        // can change its size while the spring is running.
        // Keep one stable black fill so idle, compact Live Activity, and expanded
        // chrome never swap identity or flash a translucent gray against the notch.
        MorganizerTheme.ColorToken.hubBackground
            .overlay(alignment: .top) { content }
            .overlay {
                shape.stroke(MorganizerTheme.hubBorder, lineWidth: 2 / displayScale)
                    .mask(Rectangle().padding(.top, 1 / displayScale))
                    .opacity(expanded ? 1 : 0)
                    .allowsHitTesting(false)
            }
            .clipShape(shape)
            .compositingGroup()
    }
}
