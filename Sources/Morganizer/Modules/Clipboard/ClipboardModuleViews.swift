import SwiftUI

struct ClipboardCompactView: View {
    @ObservedObject var module: ClipboardModule

    var body: some View {
        HStack(spacing: MorganizerTheme.Spacing.xs) {
            Image(systemName: "doc.on.doc")
                .foregroundStyle(MorganizerTheme.ColorToken.accent)
                .font(.system(size: 12, weight: .semibold))
            Text(module.latestPreview ?? "Clipboard")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: MorganizerTheme.Size.compactPillMinWidth - MorganizerTheme.Size.iconButton)
        }
    }
}

struct ClipboardExpandedView: View {
    @ObservedObject var module: ClipboardModule

    var body: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.md) {
            searchField
            actionRow
            entryList
            Spacer(minLength: 0)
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
        }
        .padding(.horizontal, MorganizerTheme.Spacing.md)
        .padding(.vertical, MorganizerTheme.Spacing.sm)
        .background(
            RoundedRectangle(cornerRadius: MorganizerTheme.Radius.button, style: .continuous)
                .fill(MorganizerTheme.ColorToken.tabSelected)
        )
    }

    private var actionRow: some View {
        HStack(spacing: MorganizerTheme.Spacing.md) {
            Button("Clear unpinned") {
                module.clearUnpinnedHistory()
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(MorganizerTheme.ColorToken.accent)
            .disabled(module.entries.allSatisfy(\.isPinned) || module.entries.isEmpty)

            Spacer(minLength: 0)

            Text("\(module.entries.count) items")
                .font(.system(size: 11))
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
        }
    }

    private var entryList: some View {
        Group {
            if module.filteredEntries.isEmpty {
                Text(module.searchQuery.isEmpty ? "Copy text to build history." : "No matches")
                    .font(.system(size: 12))
                    .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ScrollView {
                    LazyVStack(spacing: MorganizerTheme.Spacing.xs) {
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
        HStack(alignment: .top, spacing: MorganizerTheme.Spacing.sm) {
            VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.xxs) {
                Text(entry.text)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .truncationMode(.tail)
                Text(entry.capturedAt, style: .time)
                    .font(.system(size: 10))
                    .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
            }
            Spacer(minLength: 0)
            IconButton(
                systemImage: entry.isPinned ? "pin.fill" : "pin",
                accessibilityLabel: entry.isPinned ? "Unpin clip" : "Pin clip"
            ) {
                module.togglePin(id: entry.id)
            }
            IconButton(systemImage: "arrow.uturn.backward", accessibilityLabel: "Copy back to clipboard") {
                module.copyBack(id: entry.id)
            }
        }
        .padding(MorganizerTheme.Spacing.sm)
        .background(
            RoundedRectangle(cornerRadius: MorganizerTheme.Radius.button, style: .continuous)
                .fill(MorganizerTheme.ColorToken.tabSelected.opacity(entry.isPinned ? 1 : 0.65))
        )
    }
}

struct ClipboardSettingsView: View {
    @ObservedObject var module: ClipboardModule

    var body: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.sm) {
            Text("Clipboard")
                .font(.headline)
            Text("Polls the general pasteboard and keeps recent text clips. Concealed, transient, auto-generated, and 1Password types are never stored.")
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