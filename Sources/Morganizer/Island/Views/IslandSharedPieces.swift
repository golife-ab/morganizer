import AppKit
import SwiftUI
import UniformTypeIdentifiers


// MARK: - Shared pieces

struct AppIconView: View {
    var icon: NSImage?
    var fallback: NSImage?
    var size: CGFloat
    var body: some View {
        Group {
            if let icon { Image(nsImage: icon).resizable().interpolation(.high) }
            else if let fallback { Image(nsImage: fallback).resizable().scaledToFill().clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)) }
            else { Image(systemName: "music.note").font(.system(size: size * 0.6, weight: .semibold)).foregroundStyle(Ink.secondary) }
        }
        .frame(width: size, height: size)
    }
}

struct ArtworkView: View {
    var image: NSImage?
    var appIcon: NSImage?
    var size: CGFloat
    var radius: CGFloat = 12
    var badge = true
    var glow = false
    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            art
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Color.white.opacity(0.1), lineWidth: 0.5))
                .background {
                    // The artwork's own colours bleed softly behind it, like Apple Music.
                    if glow, let image {
                        Image(nsImage: image).resizable().scaledToFill().frame(width: size, height: size)
                            .blur(radius: size * 0.32).opacity(0.55).offset(y: size * 0.08)
                    }
                }
            if badge, image != nil, let appIcon {
                Image(nsImage: appIcon).resizable().interpolation(.high)
                    .frame(width: size * 0.36, height: size * 0.36)
                    .shadow(color: .black.opacity(0.5), radius: 3, y: 1)
                    .offset(x: size * 0.1, y: size * 0.1)
            }
        }
    }

    @ViewBuilder private var art: some View {
        if let image {
            Image(nsImage: image).resizable().interpolation(.high).scaledToFill()
        } else {
            ZStack {
                LinearGradient(colors: [Color.white.opacity(0.16), Color.white.opacity(0.06)], startPoint: .topLeading, endPoint: .bottomTrailing)
                if let appIcon { Image(nsImage: appIcon).resizable().frame(width: size * 0.55, height: size * 0.55) }
                else { Image(systemName: "music.note").font(.system(size: size * 0.36, weight: .semibold)).foregroundStyle(Ink.tertiary) }
            }
        }
    }
}

struct FileIcon: View {
    /// Reading an icon from disk on every redraw is slow, so each is read once.
    @MainActor private static let cache: NSCache<NSString, NSImage> = { let c = NSCache<NSString, NSImage>(); c.countLimit = 200; return c }()
    @MainActor private static func icon(_ url: URL) -> NSImage {
        let key = url.path as NSString
        if let hit = cache.object(forKey: key) { return hit }
        let image = NSWorkspace.shared.icon(forFile: url.path)
        if FileManager.default.fileExists(atPath: url.path) { cache.setObject(image, forKey: key) }
        return image
    }
    let url: URL
    var size: CGFloat
    var body: some View {
        Image(nsImage: Self.icon(url)).resizable().interpolation(.high).frame(width: size, height: size)
    }
}

struct PrivateCard: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "eye.slash.fill").font(.system(size: 20)).foregroundStyle(Ink.tertiary)
            Text(PrivacyGuard.shared.reason.map { "Hidden during \($0.lowercased())" } ?? "Hidden while Privacy is on").font(.system(size: 13, weight: .semibold))
            Button("Show") { PrivacyGuard.shared.manualToggle(); withAnimation(Motion.smooth) { Activities.shared.privacy = false } }.buttonStyle(ChipButtonStyle())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct EmptyCard: View {
    var symbol: String
    var title: String
    var detail: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil
    var body: some View {
        HStack(spacing: Space.l) {
            Image(systemName: symbol).font(.system(size: 22, weight: .medium)).foregroundStyle(Ink.secondary)
                .frame(width: 52, height: 52).background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(Ink.fill))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 14, weight: .semibold))
                Text(detail).font(.system(size: 12)).foregroundStyle(Ink.secondary).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            if let actionTitle, let action { Button(actionTitle, action: action).buttonStyle(ChipButtonStyle()) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
