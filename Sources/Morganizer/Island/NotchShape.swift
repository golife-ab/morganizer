import SwiftUI

/// Single chrome shape for compact and expanded island (top flush at y = 0).
struct NotchShape: Shape {
    var expanded: Bool
    var wingWidth: CGFloat
    var notchSpanWidth: CGFloat
    var notchDepth: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(wingWidth, notchSpanWidth) }
        set {
            wingWidth = newValue.first
            notchSpanWidth = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let bottomRadius = expanded ? MorganizerTheme.Radius.expandedBottom : MorganizerTheme.Radius.compactBottom
        let earRadius: CGFloat = expanded ? 12 : 8
        let ww = min(wingWidth, rect.width / 2)
        let span = min(max(notchSpanWidth, 0), max(0, rect.width - 2 * ww))
        let valleyY = notchDepth > 0 ? min(notchDepth, rect.height * 0.45) : 0

        var path = Path()

        // Bottom edge (left to right with rounded corners)
        path.move(to: CGPoint(x: bottomRadius, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX - bottomRadius, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.maxY - bottomRadius),
            control: CGPoint(x: rect.maxX, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: bottomRadius))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - bottomRadius, y: 0),
            control: CGPoint(x: rect.maxX, y: 0)
        )

        // Top-right wing
        if span > 0, valleyY > 0 {
            let wingRightStart = rect.maxX - ww
            let notchRight = wingRightStart + (ww - span) / 2 + span
            path.addLine(to: CGPoint(x: notchRight, y: 0))
            path.addQuadCurve(
                to: CGPoint(x: notchRight - earRadius, y: valleyY),
                control: CGPoint(x: notchRight, y: valleyY)
            )
            path.addLine(to: CGPoint(x: wingRightStart + earRadius, y: valleyY))
            path.addQuadCurve(
                to: CGPoint(x: wingRightStart, y: 0),
                control: CGPoint(x: wingRightStart, y: valleyY)
            )
        } else {
            path.addLine(to: CGPoint(x: rect.maxX - ww, y: 0))
        }

        // Top-left wing
        if span > 0, valleyY > 0 {
            let wingLeftEnd = ww
            let notchLeft = wingLeftEnd + (ww - span) / 2
            path.addLine(to: CGPoint(x: wingLeftEnd, y: 0))
            path.addQuadCurve(
                to: CGPoint(x: wingLeftEnd + earRadius, y: valleyY),
                control: CGPoint(x: wingLeftEnd, y: valleyY)
            )
            path.addLine(to: CGPoint(x: notchLeft - earRadius, y: valleyY))
            path.addQuadCurve(
                to: CGPoint(x: notchLeft, y: 0),
                control: CGPoint(x: notchLeft, y: valleyY)
            )
        } else {
            path.addLine(to: CGPoint(x: ww, y: 0))
        }

        path.addQuadCurve(
            to: CGPoint(x: bottomRadius, y: 0),
            control: CGPoint(x: 0, y: 0)
        )
        path.addLine(to: CGPoint(x: 0, y: rect.maxY - bottomRadius))
        path.addQuadCurve(
            to: CGPoint(x: bottomRadius, y: rect.maxY),
            control: CGPoint(x: 0, y: rect.maxY)
        )
        path.closeSubpath()
        return path
    }
}

struct NotchChrome<Content: View>: View {
    let expanded: Bool
    let screen: NotchLayout.ScreenGeometry
    @ViewBuilder let content: Content

    var body: some View {
        let wing = NotchLayout.wingWidth
        let span = screen.isNotchedDisplay ? screen.notchWidth : 0
        let depth = screen.notchHeight

        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background {
                NotchShape(
                    expanded: expanded,
                    wingWidth: wing,
                    notchSpanWidth: span,
                    notchDepth: depth
                )
                .fill(Color.black)
            }
            .overlay {
                NotchShape(
                    expanded: expanded,
                    wingWidth: wing,
                    notchSpanWidth: span,
                    notchDepth: depth
                )
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
            }
            .shadow(
                color: expanded ? Color.black.opacity(0.45) : .clear,
                radius: expanded ? MorganizerTheme.Size.panelShadowRadius : 0,
                y: expanded ? 10 : 0
            )
    }
}