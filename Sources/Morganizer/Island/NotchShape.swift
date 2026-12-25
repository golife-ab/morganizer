import SwiftUI

/// Single chrome shape for compact and expanded island (top flush at y = 0).
struct NotchShape: Shape {
    var expanded: Bool

    func path(in rect: CGRect) -> Path {
        let topCornerRadius: CGFloat = expanded ? 14 : 10
        let bottomRadius = expanded
            ? MorganizerTheme.Radius.expandedBottom
            : MorganizerTheme.Radius.compactBottom

        var path = Path()
        path.move(to: CGPoint(x: 0, y: 0))
        path.addQuadCurve(
            to: CGPoint(x: topCornerRadius, y: topCornerRadius),
            control: CGPoint(x: topCornerRadius, y: 0)
        )
        path.addLine(to: CGPoint(x: topCornerRadius, y: rect.maxY - bottomRadius))
        path.addQuadCurve(
            to: CGPoint(x: topCornerRadius + bottomRadius, y: rect.maxY),
            control: CGPoint(x: topCornerRadius, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - topCornerRadius - bottomRadius, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - topCornerRadius, y: rect.maxY - bottomRadius),
            control: CGPoint(x: rect.maxX - topCornerRadius, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - topCornerRadius, y: topCornerRadius))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: 0),
            control: CGPoint(x: rect.maxX - topCornerRadius, y: 0)
        )
        path.closeSubpath()
        return path
    }
}

struct NotchChrome<Content: View>: View {
    let expanded: Bool
    let screen: NotchLayout.ScreenGeometry
    @ViewBuilder let content: Content

    private var topCornerRadius: CGFloat {
        expanded ? 14 : 10
    }

    var body: some View {
        content
            .padding(.horizontal, topCornerRadius)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background {
                NotchShape(expanded: expanded)
                    .fill(Color.black)
            }
            .overlay {
                NotchShape(expanded: expanded)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            }
            .shadow(
                color: expanded ? Color.black.opacity(0.45) : .clear,
                radius: expanded ? MorganizerTheme.Size.panelShadowRadius : 0,
                y: expanded ? 10 : 0
            )
    }
}