import SwiftUI
import UniformTypeIdentifiers

struct ClipboardImage: View {
    let entry: ClipboardEntry
    let maxPixels: Int
    @State private var thumbnail: CGImage?

    var body: some View {
        Group {
            if let thumbnail {
                Image(decorative: thumbnail, scale: 2).resizable().scaledToFit()
            } else {
                Image(systemName: "photo")
            }
        }
        .task(id: entry.id) {
            thumbnail = nil
            let result = await Task.detached(priority: .userInitiated) { [payload = entry.payload, maxPixels] in
                payload.thumbnail(maxPixels: maxPixels)
            }.value
            if !Task.isCancelled { thumbnail = result }
        }
    }
}

struct ClipboardIcon: View {
    let entry: ClipboardEntry

    var body: some View {
        Group {
            switch entry.payload {
            case .image:
                ClipboardImage(entry: entry, maxPixels: 64)
            case let .files(urls):
                let type = UTType(filenameExtension: urls.first?.pathExtension ?? "") ?? .data
                Image(nsImage: NSWorkspace.shared.icon(for: type)).resizable().scaledToFit()
            case let .text(_, rtf, html):
                Image(systemName: rtf == nil && html == nil ? "text.alignleft" : "doc.richtext")
            }
        }
        .frame(width: 24, height: 24)
    }
}

struct ClipboardCompactView: View {
    @ObservedObject var module: ClipboardModule

    var body: some View {
        Text(module.latestPreview ?? "Clipboard")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.white)
            .lineLimit(1)
            .truncationMode(.tail)
    }
}

struct ClipboardExpandedView: View {
    @ObservedObject var module: ClipboardModule

    var body: some View {
        VStack(spacing: MorganizerTheme.Spacing.xxs) {
            if !module.entries.isEmpty || !module.searchQuery.isEmpty {
                searchField
                Divider()
            }
            entryList
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var searchField: some View {
        HStack(spacing: MorganizerTheme.Spacing.sm) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
            TextField("Search clipboard", text: $module.searchQuery)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .foregroundStyle(.white)
            if !module.searchQuery.isEmpty {
                IconButton(systemImage: "xmark.circle.fill", accessibilityLabel: "Clear search") {
                    module.searchQuery = ""
                }
            }
            Text(module.entries.count == 1 ? "1 item" : "\(module.entries.count) items")
                .font(.system(size: 11))
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                .fixedSize()
            Button("Clear unpinned") {
                module.clearUnpinnedHistory()
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
            .disabled(module.entries.allSatisfy(\.isPinned))
            .fixedSize()
        }
        .padding(.horizontal, MorganizerTheme.Spacing.sm)
        .frame(height: 30)
    }

    private var entryList: some View {
        Group {
            if module.filteredEntries.isEmpty {
                VStack(spacing: MorganizerTheme.Spacing.xs) {
                    Image(systemName: module.searchQuery.isEmpty ? "doc.on.clipboard" : "magnifyingglass")
                        .font(.system(size: 26))
                        .foregroundStyle(MorganizerTheme.ColorToken.accent)
                        .padding(.bottom, MorganizerTheme.Spacing.xxs)
                    Text(module.searchQuery.isEmpty ? "No clips yet" : "No matches")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                    Text(module.searchQuery.isEmpty ? "Copy text, images or files to see them here." : "Try another search.")
                        .font(.system(size: 12))
                        .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(module.filteredEntries) { entry in
                            ClipboardEntryRow(entry: entry, module: module)
                        }
                    }
                }
            }
        }
    }
}

private struct ClipboardEntryRow: View {
    let entry: ClipboardEntry
    @ObservedObject var module: ClipboardModule

    var body: some View {
        HStack(spacing: MorganizerTheme.Spacing.sm) {
            ClipboardIcon(entry: entry)
            Button {
                module.copyBack(id: entry.id)
            } label: {
                Text(entry.text)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(entry.text)
            Text(entry.capturedAt, style: .time)
                .font(.system(size: 11).monospacedDigit())
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                .fixedSize()
            IconButton(
                systemImage: entry.isPinned ? "pin.fill" : "pin",
                accessibilityLabel: entry.isPinned ? "Unpin clip" : "Pin clip"
            ) {
                module.togglePin(id: entry.id)
            }
            .opacity(entry.isPinned ? 1 : 0.65)
            IconButton(systemImage: "doc.on.doc", accessibilityLabel: "Copy back to clipboard") {
                module.copyBack(id: entry.id)
            }
        }
        .padding(.horizontal, MorganizerTheme.Spacing.sm)
        .frame(height: 36)
        .morganizerGlassRow(interactive: true)
    }
}

struct ClipboardSettingsView: View {
    @ObservedObject var module: ClipboardModule
    @State private var bundleID = ""

    private var candidate: String {
        bundleID.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.sm) {
            Text("Clipboard")
                .font(.headline)
            Toggle("Show Clipboard History with ⌘⇧V", isOn: $module.shortcutEnabled)
            Text("Keeps text, images and files. Skips concealed, transient, auto-generated and password-marked items. Window titles need Accessibility access.")
                .font(.subheadline)
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            AccessibilitySettingsStatusView()
            Stepper(
                value: $module.maxHistoryCount,
                in: ClipboardHistoryLimits.minimumCount ... ClipboardHistoryLimits.maximumCount
            ) {
                Text("Max history: \(module.maxHistoryCount)")
                    .font(.caption)
            }
            Text("Excluded Apps").font(.headline)
            Text("Ignore copies while these apps are active.").foregroundStyle(.secondary)
            HStack {
                TextField("App bundle ID", text: $bundleID)
                Button("Add") {
                    module.excludedApps.append(candidate)
                    bundleID = ""
                }
                .disabled(candidate.isEmpty || candidate.contains(where: \.isWhitespace) ||
                    module.excludedApps.contains { $0.caseInsensitiveCompare(candidate) == .orderedSame })
            }
            ForEach(module.excludedApps, id: \.self) { id in
                HStack {
                    Text(id).lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Button("Remove") { module.excludedApps.removeAll { $0 == id } }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}