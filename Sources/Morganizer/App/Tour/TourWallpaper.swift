// One moment of a tour scene. Nothing here keeps state: the time goes in, the picture comes out.

import AppKit
import SwiftUI

struct TourWallpaper: View {
    /// 0 is this desktop, 1 is the next one along.
    var second: CGFloat = 0
    @MainActor static var picture: NSImage? = {
        guard let screen = NSScreen.main, let url = NSWorkspace.shared.desktopImageURL(for: screen), let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let small = CGImageSourceCreateThumbnailAtIndex(src, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 1100, kCGImageSourceCreateThumbnailWithTransform: true] as CFDictionary) else { return nil }
        return NSImage(cgImage: small, size: .zero)
    }()
    var body: some View {
        GeometryReader { g in
            HStack(spacing: 0) {
                one.frame(width: g.size.width, height: g.size.height).clipped()
                one.colorMultiply(Color(red: 0.42, green: 0.52, blue: 0.95)).frame(width: g.size.width, height: g.size.height).clipped()
            }.offset(x: -g.size.width * second)
        }.clipped()
    }
    @ViewBuilder private var one: some View {
        if let picture = Self.picture { Image(nsImage: picture).resizable().scaledToFill() }
        else { LinearGradient(colors: [Color(red: 0.07, green: 0.16, blue: 0.27), Color(red: 0.13, green: 0.37, blue: 0.47), Color(red: 0.93, green: 0.62, blue: 0.42)], startPoint: .top, endPoint: .bottom) }
    }
}

/// Looks like a QR code and says nothing.
struct TourCode: View {
    var body: some View {
        Canvas { c, size in
            let n = 17, s = size.width / CGFloat(n)
            func fill(_ x: Int, _ y: Int, _ w: Int = 1, _ h: Int = 1, _ color: Color = .black) { c.fill(Path(CGRect(x: CGFloat(x) * s, y: CGFloat(y) * s, width: CGFloat(w) * s + 0.2, height: CGFloat(h) * s + 0.2)), with: .color(color)) }
            for y in 0..<n { for x in 0..<n where (x * 7 + y * 13 + x * y * 3 + (x ^ y)) % 5 < 2 { fill(x, y) } }
            for (x, y) in [(0, 0), (n - 5, 0), (0, n - 5)] { fill(x, y, 5, 5); fill(x + 1, y + 1, 3, 3, .white); fill(x + 2, y + 2) }
        }
    }
}

extension Color {
    func mix(_ other: Color, _ amount: Double) -> Color {
        guard let a = NSColor(self).usingColorSpace(.sRGB), let b = NSColor(other).usingColorSpace(.sRGB) else { return self }
        return Color(nsColor: a.blended(withFraction: amount, of: b) ?? a)
    }
}
