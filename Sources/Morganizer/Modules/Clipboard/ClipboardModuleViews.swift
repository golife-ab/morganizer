import SwiftUI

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
                    Text(module.searchQuery.isEmpty ? "Copy text to see it here." : "Try another search.")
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

    var body: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.sm) {
            Text("Clipboard")
                .font(.headline)
            Text("Keeps recent text clips. Skips concealed, transient, auto-generated, and password-marked items.")
                .font(.subheadline)
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            Stepper(
                value: $module.maxHistoryCount,
                in: ClipboardHistoryLimits.minimumCount ... ClipboardHistoryLimits.maximumCount
            ) {
                Text("Max history: \(module.maxHistoryCount)")
                    .font(.caption)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}