import AppKit

enum MenuBarIcon {
    static func image() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setShouldAntialias(true)
            NSColor.black.setStroke()
            NSColor.black.setFill()

            // Display outline.
            let stroke: CGFloat = 1.5
            let screen = CGRect(x: 1.0, y: 3.1, width: 16.0, height: 11.6)
            let outline = CGPath(roundedRect: screen.insetBy(dx: stroke / 2, dy: stroke / 2), cornerWidth: 2.8, cornerHeight: 2.8, transform: nil)
            ctx.addPath(outline)
            ctx.setLineWidth(stroke)
            ctx.setLineJoin(.round)
            ctx.strokePath()

            // Solid notch hanging from the top edge of the display.
            let notchW: CGFloat = 6.8
            let notchH: CGFloat = 2.6
            let cx: CGFloat = 9
            let top = screen.maxY + 0.2
            let left = cx - notchW / 2
            let right = cx + notchW / 2
            let bottom = screen.maxY - notchH
            let radius: CGFloat = 1.15
            let p = CGMutablePath()
            p.move(to: CGPoint(x: left, y: top))
            p.addLine(to: CGPoint(x: left, y: bottom + radius))
            p.addQuadCurve(to: CGPoint(x: left + radius, y: bottom), control: CGPoint(x: left, y: bottom))
            p.addLine(to: CGPoint(x: right - radius, y: bottom))
            p.addQuadCurve(to: CGPoint(x: right, y: bottom + radius), control: CGPoint(x: right, y: bottom))
            p.addLine(to: CGPoint(x: right, y: top))
            p.closeSubpath()
            ctx.addPath(p)
            ctx.fillPath()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Morganizer"
        return image
    }
}
