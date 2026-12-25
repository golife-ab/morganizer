import SwiftUI

struct NotesCompactView: View {
    @ObservedObject var module: NotesModule

    var body: some View {
        HStack(spacing: MorganizerTheme.Spacing.xs) {
            Image(systemName: "note.text")
                .foregroundStyle(MorganizerTheme.ColorToken.accent)
                .font(.system(size: 12, weight: .semibold))
                .accessibilityHidden(true)
            Text("Notes")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
            compactBadge
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Notes, \(module.wordCount) words")
    }

    private var compactBadge: some View {
        Text("\(module.wordCount)w")
            .font(.system(size: 10, weight: .bold, design: .rounded))
            .foregroundStyle(MorganizerTheme.ColorToken.accent)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, MorganizerTheme.Spacing.xs)
            .padding(.vertical, 2)
            .background(
                Capsule(style: .continuous)
                    .fill(MorganizerTheme.ColorToken.tabSelected)
            )
            .accessibilityHidden(true)
    }
}

struct NotesExpandedView: View {
    @ObservedObject var module: NotesModule
    @FocusState private var editorFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.sm) {
            statsRow
            editorCard
            actionRow
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear { editorFocused = true }
    }

    private var statsRow: some View {
        HStack(spacing: MorganizerTheme.Spacing.md) {
            statChip(title: "Words", value: "\(module.wordCount)")
            statChip(title: "Characters", value: "\(module.characterCount)")
            Spacer(minLength: 0)
        }
    }

    private func statChip(title: String, value: String) -> some View {
        HStack(spacing: MorganizerTheme.Spacing.xxs) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
            Text(value)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
        }
    }

    private var editorCard: some View {
        ZStack(alignment: .topLeading) {
            if module.text.isEmpty {
                Text("Jot anything here — saved automatically.")
                    .font(.system(size: 12))
                    .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                    .padding(MorganizerTheme.Spacing.md)
                    .allowsHitTesting(false)
            }
            TextEditor(text: Binding(
                get: { module.text },
                set: { module.updateText($0) }
            ))
            .scrollContentBackground(.hidden)
            .font(.system(size: 13))
            .foregroundStyle(.white)
            .focused($editorFocused)
            .padding(MorganizerTheme.Spacing.sm)
        }
        .frame(maxWidth: .infinity, minHeight: 110, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: MorganizerTheme.Radius.button, style: .continuous)
                .fill(MorganizerTheme.ColorToken.tabSelected)
        )
    }

    private var actionRow: some View {
        HStack(spacing: MorganizerTheme.Spacing.sm) {
            IconButton(systemImage: "doc.on.doc", accessibilityLabel: "Copy notes") {
                module.copyToPasteboard()
            }
            .disabled(module.text.isEmpty)
            IconButton(systemImage: "trash", accessibilityLabel: "Clear notes") {
                module.clearNotes()
            }
            .disabled(module.text.isEmpty)
            Spacer(minLength: 0)
            Text("Auto-saved")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
        }
    }
}