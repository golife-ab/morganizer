#!/usr/bin/env swift
import AppKit
import Foundation

let size = 1024
let repoRoot = URL(fileURLWithPath: CommandLine.arguments[0])
    .deletingLastPathComponent()
    .deletingLastPathComponent()
let assetsDir = repoRoot.appendingPathComponent("assets", isDirectory: true)

func drawIcon(into context: NSGraphicsContext, rect: NSRect) {
    let gradient = NSGradient(colors: [
        NSColor(calibratedRed: 0.12, green: 0.14, blue: 0.22, alpha: 1),
        NSColor(calibratedRed: 0.05, green: 0.06, blue: 0.1, alpha: 1),
    ])!
    gradient.draw(in: rect, angle: -45)

    let pill = NSBezierPath(
        roundedRect: NSRect(x: rect.width * 0.18, y: rect.height * 0.35, width: rect.width * 0.64, height: rect.height * 0.3),
        xRadius: rect.height * 0.15,
        yRadius: rect.height * 0.15
    )
    NSColor(calibratedRed: 0.35, green: 0.62, blue: 1, alpha: 1).setFill()
    pill.fill()

    let sparkle = NSString(string: "M")
    let attrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: rect.height * 0.28, weight: .bold),
        .foregroundColor: NSColor.white,
    ]
    let textSize = sparkle.size(withAttributes: attrs)
    sparkle.draw(
        at: NSPoint(x: rect.midX - textSize.width / 2, y: rect.midY - textSize.height / 2),
        withAttributes: attrs
    )
}

func renderImage(pixelSize: Int) -> NSImage {
    let image = NSImage(size: NSSize(width: pixelSize, height: pixelSize))
    image.lockFocus()
    drawIcon(into: NSGraphicsContext.current!, rect: NSRect(x: 0, y: 0, width: pixelSize, height: pixelSize))
    image.unlockFocus()
    return image
}

func savePNG(_ image: NSImage, url: URL) throws {
    guard let tiff = image.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let data = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "generate_icon", code: 1, userInfo: [NSLocalizedDescriptionKey: "PNG export failed"])
    }
    try data.write(to: url)
}

func writeIconset(at iconset: URL) throws {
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
        try savePNG(renderImage(pixelSize: pixels), url: iconset.appendingPathComponent(name))
    }
}

try FileManager.default.createDirectory(at: assetsDir, withIntermediateDirectories: true)
try savePNG(renderImage(pixelSize: size), url: assetsDir.appendingPathComponent("AppIcon.png"))

let iconset = assetsDir.appendingPathComponent("AppIcon.iconset", isDirectory: true)
try? FileManager.default.removeItem(at: iconset)
try writeIconset(at: iconset)

let icnsURL = assetsDir.appendingPathComponent("AppIcon.icns")
let task = Process()
task.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
task.arguments = ["-c", "icns", iconset.path, "-o", icnsURL.path]
try task.run()
task.waitUntilExit()
guard task.terminationStatus == 0 else {
    fputs("iconutil failed\n", stderr)
    exit(1)
}
try? FileManager.default.removeItem(at: iconset)
print("Wrote \(assetsDir.path)/AppIcon.png and AppIcon.icns")