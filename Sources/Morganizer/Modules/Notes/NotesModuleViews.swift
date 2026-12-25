import SwiftUI

struct NotesCompactView: View {
    @ObservedObject var module: NotesModule

    var body: some View {
        HStack(spacing: MorganizerTheme.Spacing.xxs) {
            Text("Notes")
                .font(.system(size: 11, weight: .semibold))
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
            .morganizerGlass(in: Capsule(style: .continuous))
            .accessibilityHidden(true)
    }
}

struct NotesExpandedView: View {
    @ObservedObject var module: NotesModule
    @FocusState private var editorFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.sm) {
            editor
            Divider()
            actionRow
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear { editorFocused = true }
    }

    private var editor: some View {
        ZStack(alignment: .topLeading) {
            if module.text.isEmpty {
                Text("Write a note…")
                    .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                    .padding(.leading, 5)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            TextEditor(text: Binding(
                get: { module.text },
                set: { module.updateText($0) }
            ))
            .scrollContentBackground(.hidden)
            .lineSpacing(3)
            .foregroundStyle(.white)
            .focused($editorFocused)
            .accessibilityLabel("Notes")
        }
        .font(.system(size: 15))
        .padding(.top, MorganizerTheme.Spacing.sm)
        .padding(.horizontal, MorganizerTheme.Spacing.xxs)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var actionRow: some View {
        HStack(spacing: MorganizerTheme.Spacing.sm) {
            Text(module.wordCount == 1 ? "1 word" : "\(module.wordCount) words")
            Text("·")
            Text(module.characterCount == 1 ? "1 character" : "\(module.characterCount) characters")
            Spacer(minLength: 0)
            Text("Auto-saved")
            IconButton(systemImage: "doc.on.doc", accessibilityLabel: "Copy notes") {
                module.copyToPasteboard()
            }
            .disabled(module.text.isEmpty)
            IconButton(systemImage: "trash", accessibilityLabel: "Clear notes") {
                module.clearNotes()
            }
            .disabled(module.text.isEmpty)
        }
        .font(.system(size: 11).monospacedDigit())
        .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
        .padding(.horizontal, MorganizerTheme.Spacing.sm)
    }
}