import AppKit
import IOKit
import Metal
import QuartzCore
import SwiftUI


// MARK: - In the island

/// The light that poured in, filling the island to the battery level: two
/// layers of liquid out of step with each other, and a bright edge.
struct LiquidLevel: View {
    var level: Double
    @State private var shown = 0.0

    private var tint: (deep: Color, bright: Color) {
        level <= 0.2 ? (Color(red: 1, green: 0.42, blue: 0.18), Color(red: 1, green: 0.74, blue: 0.36))
                     : (Color(red: 0.10, green: 0.52, blue: 0.95), Color(red: 0.36, green: 0.98, blue: 0.68))
    }

    var body: some View {
        TimelineView(.animation(paused: LivingLight.gentle)) { ctx in
            let phase = ctx.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 100)
            let front = LiquidShape(level: shown, phase: phase)
            ZStack {
                LiquidShape(level: shown, phase: phase * 0.8 + 2.4, swell: 1.7, lead: 5)
                    .fill(LinearGradient(colors: [tint.deep.opacity(0.10), tint.bright.opacity(0.22)], startPoint: .leading, endPoint: .trailing))
                front.fill(LinearGradient(stops: [.init(color: tint.deep.opacity(0.16), location: 0),
                                                  .init(color: tint.deep.opacity(0.34), location: max(0.01, shown * 0.55)),
                                                  .init(color: tint.bright.opacity(0.50), location: max(0.02, min(shown, 1)))],
                                          startPoint: .leading, endPoint: .trailing))
                LiquidShape(level: shown, phase: phase, edgeOnly: true)
                    .stroke(tint.bright.opacity(0.95), lineWidth: 1.2).shadow(color: tint.bright.opacity(0.8), radius: 4)
            }
        }
        .onAppear { withAnimation(LivingLight.gentle ? .easeOut(duration: 0.2) : .spring(response: 0.7, dampingFraction: 0.62)) { shown = level } }
        .onChange(of: level) { _, new in withAnimation(Motion.pick(Motion.morph)) { shown = new } }
        .accessibilityHidden(true)
    }
}

struct LiquidShape: Shape {
    var level: Double
    var phase: Double
    var swell = 1.0
    var lead = 0.0
    var edgeOnly = false
    var animatableData: Double { get { level } set { level = newValue } }

    func path(in r: CGRect) -> Path {
        var p = Path()
        if !edgeOnly { p.move(to: r.origin) }
        for i in 0...12 {
            let y = Double(i) / 12
            let wave = (sin(y * 4 + phase * 5) * 1.6 + sin(y * 7 - phase * 3.4) * 0.8) * swell + lead
            let at = CGPoint(x: r.minX + max(0, r.width * level + wave), y: r.minY + r.height * y)
            if edgeOnly && i == 0 { p.move(to: at) } else { p.addLine(to: at) }
        }
        if !edgeOnly { p.addLine(to: CGPoint(x: r.minX, y: r.maxY)); p.closeSubpath() }
        return p
    }
}
