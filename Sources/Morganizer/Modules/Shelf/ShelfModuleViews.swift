import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ShelfCompactView: View {
    @ObservedObject var module: ShelfModule

    var body: some View {
        Text(module.isDropTargeted ? "Drop" : (module.items.isEmpty ? "Shelf" : "\(module.items.count)"))
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.white)
            .lineLimit(1)
    }
}

struct ShelfExpandedView: View {
    @ObservedObject var module: ShelfModule

    var body: some View {
        VStack(spacing: MorganizerTheme.Spacing.xxs) {
            if module.items.isEmpty {
                dropZone
            } else {
                HStack(spacing: MorganizerTheme.Spacing.md) {
                    dropZone.frame(height: 36)
                    Button("Clear all") {
                        module.clearAll()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                    .padding(.trailing, MorganizerTheme.Spacing.sm)
                }
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(module.items) { item in
                            ShelfItemRow(module: module, item: item)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var dropZone: some View {
        let empty = module.items.isEmpty
        let targeted = module.isDropTargeted
        let accent = MorganizerTheme.ColorToken.accent
        let shape = RoundedRectangle(cornerRadius: empty ? MorganizerTheme.Radius.innerSurface : MorganizerTheme.Radius.button, style: .continuous)
        let layout = empty ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            Image(systemName: targeted ? "tray.and.arrow.down.fill" : "tray.and.arrow.down")
                .font(.system(size: empty ? 30 : 15, weight: .medium))
                .foregroundStyle(accent)
                .padding(.bottom, empty ? 4 : 0)
                .offset(y: targeted && empty ? 3 : 0)
            Text(targeted ? "Release to add files" : "Drop files here")
                .font(.system(size: empty ? 15 : 12, weight: .semibold))
                .foregroundStyle(.white)
            if empty {
                Text("Drag them out to use in another app.")
                    .font(.system(size: 12))
                    .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(shape.fill(targeted ? accent.opacity(0.15) : Color.white.opacity(0.035)))
        .overlay {
            shape.strokeBorder(
                targeted ? accent : Color.white.opacity(0.24),
                style: StrokeStyle(lineWidth: targeted ? 2 : 1, lineCap: .round, dash: targeted ? [] : [5, 5])
            )
        }
        .animation(.easeOut(duration: 0.16), value: targeted)
        .contentShape(Rectangle())
        .onDrop(of: [UTType.fileURL], isTargeted: $module.isDropTargeted) { providers in
            module.acceptDrop(providers: providers)
            return true
        }
    }
}

private struct ShelfItemRow: View {
    @ObservedObject var module: ShelfModule
    let item: ShelfItem
    private var fileURL: URL { module.url(for: item) }

    var body: some View {
        HStack(spacing: MorganizerTheme.Spacing.sm) {
            Image(systemName: "doc.fill")
                .foregroundStyle(MorganizerTheme.ColorToken.accent.opacity(0.85))
                .font(.system(size: 15))
            Text(item.displayName)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: MorganizerTheme.Spacing.xxs) {
                IconButton(systemImage: "eye", accessibilityLabel: "Quick Look") {
                    module.quickLook(item: item)
                }
                ShelfShareButton(fileURL: fileURL)
                IconButton(systemImage: "trash", accessibilityLabel: "Remove from shelf") {
                    module.removeItem(id: item.id)
                }
            }
        }
        .padding(.horizontal, MorganizerTheme.Spacing.sm)
        .frame(height: 36)
        .contentShape(Rectangle())
        .morganizerGlassRow(interactive: true)
        .onDrag {
            let provider = NSItemProvider(object: fileURL as NSURL)
            provider.suggestedName = item.displayName
            return provider
        }
    }
}

struct ShelfSettingsView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.sm) {
            Text("Shelf")
                .font(.headline)
            Text("Stores copies of dropped files in Application Support. Use Quick Look or drag items out to share them elsewhere.")
                .font(.subheadline)
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}