import SwiftUI

struct WindowUndoCompactView: View {
    @ObservedObject var module: WindowUndoModule

    var body: some View {
        Text(module.lastClosedPreview ?? "Undo")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.white)
            .lineLimit(1)
            .truncationMode(.tail)
    }
}

struct WindowUndoExpandedView: View {
    @ObservedObject var module: WindowUndoModule

    var body: some View {
        VStack(spacing: MorganizerTheme.Spacing.xxs) {
            if module.entries.isEmpty {
                emptyState
            } else {
                actionRow
                Divider()
                entryList
            }
            if !module.isAccessibilityTrusted {
                permissionBanner
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear { module.refreshAccessibilityStatus() }
    }

    private var permissionBanner: some View {
        HStack(spacing: MorganizerTheme.Spacing.sm) {
            Image(systemName: "accessibility")
            Text("Allow access to read window titles and document paths.")
                .font(.system(size: 12))
            Spacer(minLength: 0)
            Button("Open Accessibility Settings") {
                module.openAccessibilitySettings()
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(MorganizerTheme.ColorToken.accent)
            .fixedSize()
        }
        .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
        .frame(minHeight: 28)
        .padding(.horizontal, MorganizerTheme.Spacing.sm)
    }

    private var actionRow: some View {
        HStack(spacing: MorganizerTheme.Spacing.md) {
            Button("Reopen Last") {
                module.reopenLast()
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(MorganizerTheme.ColorToken.accent)
            .keyboardShortcut("z", modifiers: [.control, .option])

            Text(WindowUndoShortcut.displayLabel)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)

            Spacer(minLength: 0)

            Text(module.entries.count == 1 ? "1 item" : "\(module.entries.count) items")
                .font(.system(size: 11))
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
            Button("Clear") {
                module.clearHistory()
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
        }
        .frame(height: 30)
        .padding(.horizontal, MorganizerTheme.Spacing.sm)
    }

    private var emptyState: some View {
        VStack(spacing: MorganizerTheme.Spacing.xs) {
            Image(systemName: "arrow.counterclockwise")
                .font(.system(size: 26))
                .foregroundStyle(MorganizerTheme.ColorToken.accent)
                .padding(.bottom, MorganizerTheme.Spacing.xxs)
            Text("No recently closed windows")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
            Text("Press \(WindowUndoShortcut.displayLabel) to reopen the last window or app you closed.")
                .font(.system(size: 12))
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var entryList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(module.entries) { entry in
                    WindowUndoEntryRow(entry: entry, module: module)
                }
            }
        }
    }
}

private struct WindowUndoEntryRow: View {
    let entry: ClosedWindowEntry
    @ObservedObject var module: WindowUndoModule

    var body: some View {
        HStack(spacing: MorganizerTheme.Spacing.sm) {
            Button {
                module.reopen(id: entry.id)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.displayTitle)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    if !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Text(WindowUndoFormatting.relativeTimestamp(from: entry.closedAt))
                .font(.system(size: 11).monospacedDigit())
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                .fixedSize()
            IconButton(systemImage: "arrow.uturn.backward", accessibilityLabel: "Reopen") {
                module.reopen(id: entry.id)
            }
            IconButton(systemImage: "trash", accessibilityLabel: "Remove from history") {
                module.removeEntry(id: entry.id)
            }
        }
        .padding(.horizontal, MorganizerTheme.Spacing.sm)
        .frame(height: 48)
        .morganizerGlassRow(interactive: true)
    }

    private var subtitle: String {
        var parts = entry.displayTitle == entry.appName ? [] : [entry.appName]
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
