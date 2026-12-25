import SwiftUI

struct WindowUndoCompactView: View {
    @ObservedObject var module: WindowUndoModule

    var body: some View {
        HStack(spacing: MorganizerTheme.Spacing.xs) {
            Image(systemName: "macwindow")
                .foregroundStyle(MorganizerTheme.ColorToken.accent)
                .font(.system(size: 12, weight: .semibold))
            Text(module.lastClosedPreview ?? "Undo")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: MorganizerTheme.Size.compactPillMinWidth - MorganizerTheme.Size.iconButton)
        }
    }
}

struct WindowUndoExpandedView: View {
    @ObservedObject var module: WindowUndoModule

    var body: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.md) {
            if !module.isAccessibilityTrusted {
                permissionBanner
            }
            actionRow
            entryList
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear { module.refreshAccessibilityStatus() }
    }

    private var permissionBanner: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.xs) {
            Text("Accessibility access is needed to read window titles and document paths.")
                .font(.system(size: 12))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
            Button("Open Accessibility Settings") {
                module.openAccessibilitySettings()
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(MorganizerTheme.ColorToken.accent)
        }
        .padding(MorganizerTheme.Spacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: MorganizerTheme.Radius.button, style: .continuous)
                .fill(MorganizerTheme.ColorToken.tabSelected)
        )
    }

    private var actionRow: some View {
        HStack(spacing: MorganizerTheme.Spacing.md) {
            Button("Reopen Last") {
                module.reopenLast()
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(MorganizerTheme.ColorToken.accent)
            .disabled(module.entries.isEmpty)
            .keyboardShortcut("z", modifiers: [.control, .option])

            Text(WindowUndoShortcut.displayLabel)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)

            Spacer(minLength: 0)

            Button("Clear") {
                module.clearHistory()
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
            .disabled(module.entries.isEmpty)

            Text("\(module.entries.count) items")
                .font(.system(size: 11))
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
        }
    }

    private var entryList: some View {
        Group {
            if module.entries.isEmpty {
                Text("Closed windows and apps appear here.")
                    .font(.system(size: 12))
                    .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ScrollView {
                    LazyVStack(spacing: MorganizerTheme.Spacing.xs) {
                        ForEach(module.entries) { entry in
                            WindowUndoEntryRow(entry: entry, module: module)
                        }
                    }
                }
            }
        }
    }
}

private struct WindowUndoEntryRow: View {
    let entry: ClosedWindowEntry
    @ObservedObject var module: WindowUndoModule

    var body: some View {
        HStack(alignment: .top, spacing: MorganizerTheme.Spacing.sm) {
            Button {
                module.reopen(id: entry.id)
            } label: {
                VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.xxs) {
                    Text(entry.displayTitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)

            IconButton(systemImage: "arrow.uturn.backward", accessibilityLabel: "Reopen") {
                module.reopen(id: entry.id)
            }
            IconButton(systemImage: "trash", accessibilityLabel: "Remove from history") {
                module.removeEntry(id: entry.id)
            }
        }
        .padding(MorganizerTheme.Spacing.sm)
        .background(
            RoundedRectangle(cornerRadius: MorganizerTheme.Radius.button, style: .continuous)
                .fill(MorganizerTheme.ColorToken.tabSelected.opacity(0.65))
        )
    }

    private var subtitle: String {
        var parts = [entry.appName, WindowUndoFormatting.relativeTimestamp(from: entry.closedAt)]
        if let documentURL = entry.documentURL {
            parts.append(documentURL.path)
        }
        return parts.joined(separator: " · ")
    }
}

struct WindowUndoSettingsView: View {
    @ObservedObject var module: WindowUndoModule

    var body: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.sm) {
            Text("Undo")
                .font(.headline)
            Text("Keeps the last \(WindowUndoHistoryLimits.maximumCount) closed windows and apps. Reopen Last uses \(WindowUndoShortcut.displayLabel). Window titles need Accessibility access.")
                .font(.subheadline)
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            if !module.isAccessibilityTrusted {
                Button("Open Accessibility Settings") {
                    module.openAccessibilitySettings()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { module.refreshAccessibilityStatus() }
    }
}
