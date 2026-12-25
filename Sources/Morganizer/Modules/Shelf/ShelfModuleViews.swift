import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ShelfCompactView: View {
    @ObservedObject var module: ShelfModule

    var body: some View {
        HStack(spacing: MorganizerTheme.Spacing.xs) {
            Image(systemName: module.items.isEmpty ? "tray" : "tray.full.fill")
                .foregroundStyle(MorganizerTheme.ColorToken.accent)
                .font(.system(size: 12, weight: .semibold))
            Text(module.items.isEmpty ? "Shelf" : "\(module.items.count) on shelf")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .truncationMode(.tail)
        }
    }
}

struct ShelfExpandedView: View {
    @ObservedObject var module: ShelfModule

    var body: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.md) {
            headerRow
            dropZone
            itemList
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var headerRow: some View {
        HStack {
            Text("File shelf")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
            Spacer(minLength: MorganizerTheme.Spacing.sm)
            Button("Clear all") {
                module.clearAll()
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
            .disabled(module.items.isEmpty)
        }
    }

    private var dropZone: some View {
        RoundedRectangle(cornerRadius: MorganizerTheme.Radius.button, style: .continuous)
            .strokeBorder(
                module.isDropTargeted ? MorganizerTheme.ColorToken.accent : MorganizerTheme.ColorToken.pillStroke,
                style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])
            )
            .background(
                RoundedRectangle(cornerRadius: MorganizerTheme.Radius.button, style: .continuous)
                    .fill(MorganizerTheme.ColorToken.tabSelected.opacity(module.isDropTargeted ? 0.9 : 0.5))
            )
            .frame(height: 52)
            .overlay {
                Text("Drop files here")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                    .lineLimit(1)
            }
            .onDrop(of: [UTType.fileURL], isTargeted: $module.isDropTargeted) { providers in
                module.acceptDrop(providers: providers)
                return true
            }
    }

    private var itemList: some View {
        Group {
            if module.items.isEmpty {
                Text("Drag files out to the Finder or another app.")
                    .font(.system(size: 12))
                    .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                    .lineLimit(2)
            } else {
                ScrollView {
                    LazyVStack(spacing: MorganizerTheme.Spacing.xs) {
                        ForEach(module.items) { item in
                            ShelfItemRow(module: module, item: item)
                        }
                    }
                }
                .frame(maxHeight: 120)
            }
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
                .font(.system(size: 11))
            Text(item.displayName)
                .font(.system(size: 12, weight: .medium))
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
        .padding(.vertical, MorganizerTheme.Spacing.xs)
        .background(
            RoundedRectangle(cornerRadius: MorganizerTheme.Radius.button, style: .continuous)
                .fill(MorganizerTheme.ColorToken.tabSelected)
        )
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