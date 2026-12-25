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
        if topRadius < 0.5 {
            path.move(to: CGPoint(x: 0, y: 0))
            path.addLine(to: CGPoint(x: 0, y: rect.maxY - bottomRadius))
        } else {
            path.move(to: CGPoint(x: 0, y: 0))
            path.addQuadCurve(
                to: CGPoint(x: topRadius, y: topRadius),
                control: CGPoint(x: topRadius, y: 0)
            )
            path.addLine(to: CGPoint(x: topRadius, y: rect.maxY - bottomRadius))
        }
        path.addQuadCurve(
            to: CGPoint(x: topRadius + bottomRadius, y: rect.maxY),
            control: CGPoint(x: topRadius, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - topRadius - bottomRadius, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - topRadius, y: rect.maxY - bottomRadius),
            control: CGPoint(x: rect.maxX - topRadius, y: rect.maxY)
        )
        if topRadius < 0.5 {
            path.addLine(to: CGPoint(x: rect.maxX, y: 0))
        } else {
            path.addLine(to: CGPoint(x: rect.maxX - topRadius, y: topRadius))
            path.addQuadCurve(
                to: CGPoint(x: rect.maxX, y: 0),
                control: CGPoint(x: rect.maxX - topRadius, y: 0)
            )
        }
        path.closeSubpath()
        return path
    }
}

struct NotchChrome<Content: View>: View {
    let expanded: Bool
    let liveActivity: Bool
    let seamlessIdle: Bool
    @ViewBuilder let content: Content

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
        content
            .padding(.horizontal, seamlessIdle ? 0 : topCornerRadius)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background {
                NotchShape(topCornerRadius: topCornerRadius, bottomCornerRadius: bottomCornerRadius)
                    .fill(Color.black)
            }
            .overlay {
                if !seamlessIdle {
                    NotchShape(topCornerRadius: topCornerRadius, bottomCornerRadius: bottomCornerRadius)
                        .stroke(
                            expanded ? Color.white.opacity(0.10) : Color.white.opacity(0.04),
                            lineWidth: expanded ? 1 : 0.5
                        )
                }
            }
            .shadow(
                color: expanded ? Color.black.opacity(0.42) : .clear,
                radius: expanded ? MorganizerTheme.Size.panelShadowRadius : 0,
                y: expanded ? 10 : 0
            )
    }
}
