import AppKit
import SwiftUI

struct ClipboardVisualEffect: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = .behindWindow
        view.state = .active
        view.isEmphasized = false
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = .behindWindow
        nsView.state = .active
    }
}

struct ClipboardGlassBackground<S: InsettableShape>: View {
    let shape: S
    let selected: Bool

    var body: some View {
        ZStack {
            ClipboardVisualEffect()
            Color.black.opacity(selected ? 0.38 : 0.55)
            if selected {
                LinearGradient(
                    colors: [
                        Color(red: 0.22, green: 0.52, blue: 0.96).opacity(0.58),
                        Color(red: 0.10, green: 0.34, blue: 0.78).opacity(0.50)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
        .clipShape(shape)
    }
}

struct ClipboardHistoryCard: View {
    let entry: ClipboardEntry
    let selected: Bool
    let onSelect: () -> Void
    let onPaste: () -> Void
    let onTogglePin: () -> Void
    @State private var hovering = false

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 18, style: .continuous)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            content
            footer
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ClipboardGlassBackground(shape: shape, selected: selected)
        }
        .overlay {
            shape.strokeBorder(
                selected
                    ? Color(red: 0.38, green: 0.78, blue: 1.0)
                    : Color.white.opacity(0.12),
                lineWidth: selected ? 1.5 : 1
            )
        }
        .overlay(alignment: .topTrailing) {
            pinButton
                .padding(.top, 10)
                .padding(.trailing, 10)
        }
        .shadow(color: .black.opacity(selected ? 0.42 : 0.34), radius: selected ? 16 : 12, y: 8)
        .contentShape(shape)
        .onHover { hovering = $0 }
        .onTapGesture {
            if selected {
                onPaste()
            } else {
                onSelect()
            }
        }
    }

    @ViewBuilder private var content: some View {
        switch entry.payload {
        case .image:
            imageContent
        case let .files(urls):
            fileContent(urls)
        case .text:
            textContent
        }
    }

    private var imageContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                ClipboardCardThumbnail(entry: entry)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Copied media")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                    Text("Image")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.52))
                }
                Spacer(minLength: 22)
            }
            metadataRow(label: "Size", value: ClipboardPresentation.byteSize(entry.payload.byteCount))
            if let size = entry.payload.imagePixelSize {
                metadataRow(
                    label: "Resolution",
                    value: ClipboardPresentation.resolution(width: size.width, height: size.height)
                )
            }
        }
    }

    private func fileContent(_ urls: [URL]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                ClipboardFileThumbnail(url: urls.first)
                VStack(alignment: .leading, spacing: 3) {
                    Text(fileTitle(urls))
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(urls.count == 1 ? "File" : "\(urls.count) files")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.52))
                }
                Spacer(minLength: 22)
            }
            if let bytes = entry.payload.fileByteCount {
                metadataRow(label: "Size", value: ClipboardPresentation.byteSize(bytes))
            }
        }
    }

    private var textContent: some View {
        Text(entry.payload.plain?.label ?? entry.text)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Color.white.opacity(0.96))
            .lineLimit(4)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.trailing, 18)
    }

    private var pinButton: some View {
        Button(action: onTogglePin) {
            Image(systemName: entry.isPinned ? "pin.fill" : "pin")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white.opacity(entry.isPinned ? 0.92 : 0.7))
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(entry.isPinned || hovering || selected ? 1 : 0)
        .allowsHitTesting(entry.isPinned || hovering || selected)
        .accessibilityLabel(entry.isPinned ? "Unpin clip" : "Pin clip")
        .help(entry.isPinned ? "Unpin clip" : "Pin clip")
    }

    private var footer: some View {
        HStack(spacing: 8) {
            ClipboardSourceIcon(source: entry.source)
            Text(ClipboardPresentation.sourceName(entry.source))
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
            if let detail = ClipboardPresentation.sourceWindowDetail(entry.source) {
                Text(detail)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.48))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Spacer(minLength: 8)
            Text(ClipboardPresentation.timestamp(entry.capturedAt))
                .font(.system(size: 13, weight: .medium).monospacedDigit())
                .foregroundStyle(.white.opacity(0.48))
                .fixedSize()
        }
    }

    private func metadataRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
            Spacer()
            Text(value)
                .font(.system(size: 13, weight: .medium).monospacedDigit())
                .foregroundStyle(.white.opacity(0.55))
        }
    }

    private func fileTitle(_ urls: [URL]) -> String {
        if urls.count == 1 {
            return urls[0].lastPathComponent
        }
        return urls.map(\.lastPathComponent).joined(separator: ", ")
    }
}

private struct ClipboardCardThumbnail: View {
    let entry: ClipboardEntry
    @State private var thumbnail: CGImage?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.white.opacity(0.06))
            if let thumbnail {
                Image(decorative: thumbnail, scale: 1)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "photo")
                    .foregroundStyle(.white.opacity(0.45))
            }
        }
        .frame(width: 92, height: 56)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
        }
        .onAppear {
            thumbnail = entry.payload.thumbnail(maxPixels: 184)
        }
    }
}

private struct ClipboardFileThumbnail: View {
    let url: URL?

    var body: some View {
        let image = fileImage
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.white.opacity(0.06))
            Image(nsImage: image)
                .resizable()
                .scaledToFit()
                .padding(8)
        }
        .frame(width: 92, height: 56)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
        }
    }

    private var fileImage: NSImage {
        if let url {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return NSWorkspace.shared.icon(for: .data)
    }
}

private struct ClipboardSourceIcon: View {
    let source: ClipboardSource

    var body: some View {
        Group {
            if let icon = ClipboardPresentation.applicationIcon(for: source) {
                Image(nsImage: icon)
                    .resizable()
                    .scaledToFit()
            } else {
                Image(systemName: "app.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.7))
            }
        }
        .frame(width: 20, height: 20)
        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
    }
}
