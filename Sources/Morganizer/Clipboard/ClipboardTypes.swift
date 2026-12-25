// Clipboard history: a floating glass tray of everything you've copied.
//
// It is deliberately NOT part of the island. Press ⌃⌥V and a tray rises from
// the bottom of the screen; ← → to choose, ↩ to paste into the app you were
// using, type to search, Esc to close. Passwords from password managers and
// anything marked concealed are never recorded, and nothing is recorded while
// privacy mode is on.

import AppKit
import WebKit
import SwiftUI
import Observation
import UniformTypeIdentifiers
import ImageIO
import Vision


struct ClipItem: Identifiable, Codable, Equatable {
    enum Kind: String, Codable, CaseIterable { case text, link, color, image, file }
    var id = UUID()
    var kind: Kind
    var text: String
    var filePaths: [String] = []
    var imageFile: String?
    var appBundleID: String?
    var date = Date()
    var pinned = false
    /// Words found inside an image, so search can find it. Read on this Mac.
    var words: String?

    var title: String {
        switch kind {
        case .text: return "Text"
        case .link: return "Link"
        case .color: return "Colour"
        case .image: return "Image"
        case .file: return filePaths.count > 1 ? "\(filePaths.count) Files" : "File"
        }
    }
    var symbol: String {
        switch kind {
        case .text: return "text.alignleft"
        case .link: return "link"
        case .color: return "paintpalette.fill"
        case .image: return "photo.fill"
        case .file: return "doc.fill"
        }
    }
    var tint: Color {
        switch kind {
        case .text: return Color(red: 0.45, green: 0.66, blue: 1.0)
        case .link: return Color(red: 0.35, green: 0.86, blue: 0.82)
        case .color: return ClipItem.color(from: text) ?? .pink
        case .image: return Color(red: 1.0, green: 0.55, blue: 0.72)
        case .file: return Color(red: 1.0, green: 0.72, blue: 0.36)
        }
    }

    @MainActor var dragProvider: NSItemProvider {
        switch kind {
        case .file: return NSItemProvider(object: URL(fileURLWithPath: filePaths.first ?? "") as NSURL)
        case .image: return ClipboardModel.shared.image(for: self).map { NSItemProvider(object: $0) } ?? NSItemProvider()
        default: return NSItemProvider(object: text as NSString)
        }
    }

    static func color(from s: String) -> Color? {
        let hex = s.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "#", with: "")
        guard [3, 6].contains(hex.count), let v = UInt32(hex, radix: 16) else { return nil }
        if hex.count == 3 {
            let r = Double((v >> 8) & 0xF) / 15, g = Double((v >> 4) & 0xF) / 15, b = Double(v & 0xF) / 15
            return Color(red: r, green: g, blue: b)
        }
        return Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

enum ClipFilter: String, CaseIterable, Identifiable {
    case all, text, links, images, files, colors, pinned
    var id: String { rawValue }
    var title: String {
        switch self {
        case .all: return "All"
        case .text: return "Text"
        case .links: return "Links"
        case .images: return "Images"
        case .files: return "Files"
        case .colors: return "Colours"
        case .pinned: return "Pinned"
        }
    }
}

