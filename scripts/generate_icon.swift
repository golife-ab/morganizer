#!/usr/bin/env swift
import AppKit
import Foundation

// Generates Morganizer's macOS app icon (assets/AppIcon.png and assets/AppIcon.icns).
// Usage: swift scripts/generate_icon.swift
// Every size is rendered directly from vector geometry so small sizes stay crisp.

let repoRoot = URL(fileURLWithPath: CommandLine.arguments[0])
    .deletingLastPathComponent()
    .deletingLastPathComponent()
let assetsDir = repoRoot.appendingPathComponent("assets", isDirectory: true)

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

/// Continuous-corner rounded rectangle (superellipse corners), matching the macOS icon shape.
func continuousRoundedRect(_ rect: CGRect, radius: CGFloat) -> CGPath {
    let r = min(radius, min(rect.width, rect.height) / 2)
    let n: CGFloat = 4.2
    let p = CGMutablePath()
    let steps = 48
    func corner(_ cx: CGFloat, _ cy: CGFloat, _ a0: CGFloat, _ a1: CGFloat) {
        for i in 0...steps {
            let t = a0 + (a1 - a0) * CGFloat(i) / CGFloat(steps)
            let c = cos(t), sn = sin(t)
            let x = cx + r * copysign(pow(abs(c), 2 / n), c)
            let y = cy + r * copysign(pow(abs(sn), 2 / n), sn)
            if p.isEmpty { p.move(to: CGPoint(x: x, y: y)) }
            else { p.addLine(to: CGPoint(x: x, y: y)) }
        }
    }
    // Start at bottom edge, go counter-clockwise. Angles in standard math orientation.
    corner(rect.maxX - r, rect.minY + r, -.pi / 2, 0)
    corner(rect.maxX - r, rect.maxY - r, 0, .pi / 2)
    corner(rect.minX + r, rect.maxY - r, .pi / 2, .pi)
    corner(rect.minX + r, rect.minY + r, .pi, 3 * .pi / 2)
    p.closeSubpath()
    return p
}

/// MacBook-style notch hanging from the top edge: concave shoulders, rounded bottom corners.
func notchPath(centerX: CGFloat, top: CGFloat, halfWidth: CGFloat, depth: CGFloat, shoulder: CGFloat, corner: CGFloat) -> CGPath {
    let p = CGMutablePath()
    let left = centerX - halfWidth
    let right = centerX + halfWidth
    let bottom = top - depth
    let overshoot: CGFloat = 40
    p.move(to: CGPoint(x: left - shoulder, y: top + overshoot))
    p.addLine(to: CGPoint(x: left - shoulder, y: top))
    p.addCurve(to: CGPoint(x: left, y: top - shoulder),
               control1: CGPoint(x: left - shoulder * 0.45, y: top),
               control2: CGPoint(x: left, y: top - shoulder * 0.45))
    p.addLine(to: CGPoint(x: left, y: bottom + corner))
    p.addCurve(to: CGPoint(x: left + corner, y: bottom),
               control1: CGPoint(x: left, y: bottom + corner * 0.45),
               control2: CGPoint(x: left + corner * 0.45, y: bottom))
    p.addLine(to: CGPoint(x: right - corner, y: bottom))
    p.addCurve(to: CGPoint(x: right, y: bottom + corner),
               control1: CGPoint(x: right - corner * 0.45, y: bottom),
               control2: CGPoint(x: right, y: bottom + corner * 0.45))
    p.addLine(to: CGPoint(x: right, y: top - shoulder))
    p.addCurve(to: CGPoint(x: right + shoulder, y: top),
               control1: CGPoint(x: right, y: top - shoulder * 0.45),
               control2: CGPoint(x: right + shoulder * 0.45, y: top))
    p.addLine(to: CGPoint(x: right + shoulder, y: top + overshoot))
    p.closeSubpath()
    return p
}

func glowFill(_ ctx: CGContext, _ path: CGPath, color: CGColor, glow: CGColor, blur: CGFloat) {
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: blur, color: glow)
    ctx.addPath(path)
    ctx.setFillColor(color)
    ctx.fillPath()
    ctx.restoreGState()
    ctx.addPath(path)
    ctx.setFillColor(color)
    ctx.fillPath()
}

func drawIcon(_ ctx: CGContext, pixelSize: Int) {
    let s = CGFloat(pixelSize) / 1024
    ctx.scaleBy(x: s, y: s)
    ctx.setAllowsAntialiasing(true)
    ctx.interpolationQuality = .high

    // macOS icon grid: 824 x 824 body centered in the 1024 canvas.
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let shape = continuousRoundedRect(body, radius: 186)

    // Soft drop shadow.
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: rgb(0x000000, 0.38))
    ctx.addPath(shape)
    ctx.setFillColor(rgb(0x0B0D14))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(shape)
    ctx.clip()

    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let bg = CGGradient(colorsSpace: space, colors: [rgb(0x1B2133), rgb(0x111522), rgb(0x0B0D14)] as CFArray, locations: [0, 0.55, 1])!
    ctx.drawLinearGradient(bg, start: CGPoint(x: 512, y: body.maxY), end: CGPoint(x: 512, y: body.minY), options: [])

    let sheen = CGGradient(colorsSpace: space, colors: [rgb(0xFFFFFF, 0.07), rgb(0xFFFFFF, 0)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(sheen, start: CGPoint(x: 512, y: body.maxY), end: CGPoint(x: 512, y: body.maxY - 300), options: [])

    // Inner glass rim highlight.
    ctx.saveGState()
    ctx.addPath(shape)
    ctx.clip()
    let rim = CGGradient(colorsSpace: space, colors: [rgb(0xFFFFFF, 0.30), rgb(0xFFFFFF, 0.06), rgb(0xFFFFFF, 0.02)] as CFArray, locations: [0, 0.5, 1])!
    ctx.saveGState()
    ctx.addPath(continuousRoundedRect(body.insetBy(dx: 2.5, dy: 2.5), radius: 183.5))
    ctx.setLineWidth(5)
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    ctx.drawLinearGradient(rim, start: CGPoint(x: 512, y: body.maxY), end: CGPoint(x: 512, y: body.minY), options: [])
    ctx.restoreGState()
    ctx.restoreGState()

    let notch = notchPath(centerX: 512, top: body.maxY, halfWidth: 196, depth: 150, shoulder: 48, corner: 58)

    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 70, color: rgb(0x5AA8FF, 0.28))
    ctx.addPath(notch)
    ctx.setFillColor(rgb(0x000000))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.addPath(notch)
    ctx.setFillColor(rgb(0x000000))
    ctx.fillPath()

    ctx.saveGState()
    ctx.addPath(notch)
    ctx.setStrokeColor(rgb(0x9CC4FF, 0.42))
    ctx.setLineWidth(3)
    ctx.strokePath()
    ctx.restoreGState()

    let accentY: CGFloat = body.maxY - 84
    let pill = CGPath(roundedRect: CGRect(x: 512 - 62, y: accentY - 15, width: 124, height: 30), cornerWidth: 15, cornerHeight: 15, transform: nil)
    glowFill(ctx, pill, color: rgb(0xEAF3FF, 0.96), glow: rgb(0x6FB4FF, 0.9), blur: 26)
    for dx: CGFloat in [-112, 112] {
        let dot = CGPath(ellipseIn: CGRect(x: 512 + dx - 14, y: accentY - 14, width: 28, height: 28), transform: nil)
        glowFill(ctx, dot, color: rgb(0x8FC0FF, 0.9), glow: rgb(0x6FB4FF, 0.8), blur: 20)
    }

    ctx.restoreGState()

}

func renderPNG(pixelSize: Int) -> Data {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(data: nil, width: pixelSize, height: pixelSize, bitsPerComponent: 8, bytesPerRow: 0,
                        space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    drawIcon(ctx, pixelSize: pixelSize)
    let image = ctx.makeImage()!
    let rep = NSBitmapImageRep(cgImage: image)
    return rep.representation(using: .png, properties: [:])!
}

try FileManager.default.createDirectory(at: assetsDir, withIntermediateDirectories: true)
try renderPNG(pixelSize: 1024).write(to: assetsDir.appendingPathComponent("AppIcon.png"))

let iconset = assetsDir.appendingPathComponent("AppIcon.iconset", isDirectory: true)
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
let entries: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]
for (name, pixels) in entries {
    try renderPNG(pixelSize: pixels).write(to: iconset.appendingPathComponent(name))
}

let task = Process()
task.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
task.arguments = ["-c", "icns", iconset.path, "-o", assetsDir.appendingPathComponent("AppIcon.icns").path]
try task.run()
task.waitUntilExit()
guard task.terminationStatus == 0 else {
    fputs("iconutil failed\n", stderr)
    exit(1)
}
try? FileManager.default.removeItem(at: iconset)
print("Wrote \(assetsDir.path)/AppIcon.png and AppIcon.icns")

