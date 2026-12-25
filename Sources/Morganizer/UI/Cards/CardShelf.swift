import AppKit
import SwiftUI
import UniformTypeIdentifiers


// MARK: - Shelf

struct ShelfCard: View {
    @State private var hovered: URL?
    var body: some View {
        let a = Activities.shared
        if a.files.isEmpty {
            VStack(spacing: 6) {
                Image(systemName: "tray.and.arrow.down.fill").font(.system(size: 22)).foregroundStyle(Ink.secondary)
                    .symbolEffect(.bounce, value: IslandModel.shared.dropTargeted)
                Text("Drop files on the island").font(.system(size: 14, weight: .semibold))
                Text(a.shelfMessage.isEmpty ? "Keep them close while you work. The originals stay put." : a.shelfMessage)
                    .font(.system(size: 12)).foregroundStyle(a.shelfMessage.isEmpty ? Ink.secondary : Ink.alarm)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.white.opacity(IslandModel.shared.dropTargeted ? 0.5 : 0.18), style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white.opacity(IslandModel.shared.dropTargeted ? 0.06 : 0.02)))
            .padding(.bottom, 2)
        } else {
            VStack(spacing: Space.s) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Space.s) {
                        ForEach(a.files, id: \.self) { url in
                            FileTile(url: url, hovered: hovered == url)
                                .onHover { hovered = $0 ? url : (hovered == url ? nil : hovered) }
                                .transition(.scale(scale: 0.6).combined(with: .opacity))
                        }
                    }
                    .padding(.vertical, 3)
                }
                HStack(spacing: Space.s) {
                    Text(a.shelfMessage.isEmpty ? "\(a.files.count) item\(a.files.count == 1 ? "" : "s") · drag one out to use it" : a.shelfMessage)
                        .font(.system(size: 11)).foregroundStyle(a.shelfMessage.isEmpty ? Ink.tertiary : Ink.alarm)
                    Spacer()
                    Button { a.airDrop(a.files) } label: { Label("AirDrop", systemImage: "airplayaudio") }.buttonStyle(ChipButtonStyle())
                    Button("Clear") { a.clearShelf() }.buttonStyle(ChipButtonStyle())
                }
            }
        }
    }
}

struct FileTile: View {
    let url: URL
    let hovered: Bool
    var body: some View {
        VStack(spacing: 5) {
            FileIcon(url: url, size: 42)
            Text(url.lastPathComponent).font(.system(size: 10, weight: .medium)).lineLimit(2).multilineTextAlignment(.center)
                .foregroundStyle(Ink.secondary).frame(width: 68, height: 26, alignment: .top)
        }
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(hovered ? Ink.fillHover : Ink.fill))
        .overlay(alignment: .topTrailing) {
            if hovered {
                Button { Activities.shared.remove(url) } label: { Image(systemName: "xmark").font(.system(size: 8, weight: .bold)) }
                    .buttonStyle(IconButtonStyle(size: 18, filled: true)).offset(x: 4, y: -4)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .scaleEffect(hovered ? 1.04 : 1)
        .animation(Motion.snappy, value: hovered)
        .onTapGesture(count: 2) { NSWorkspace.shared.open(url) }
        .onTapGesture { Activities.shared.preview(url) }
        .onDrag { NSItemProvider(object: url as NSURL) }
        .contextMenu {
            Button("Open") { NSWorkspace.shared.open(url) }
            Button("Quick Look") { Activities.shared.preview(url) }
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
            Button("AirDrop") { Activities.shared.airDrop([url]) }
            Divider()
            Button("Remove from Shelf") { Activities.shared.remove(url) }
        }
        .help(url.lastPathComponent)
    }
}
