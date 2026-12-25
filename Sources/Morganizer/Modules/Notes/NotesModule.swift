import AppKit
import Combine
import Foundation
import SwiftUI

public final class NotesModule: MorganizerModule {
    public let id = "notes"
    public let title = "Notes"
    public let systemImage = "note.text"
    @Published public var isEnabled = true

    @Published public private(set) var text = ""
    @Published public private(set) var characterCount = 0
    @Published public private(set) var wordCount = 0

    private let storage: NotesScratchpadStoring
    private let debounceInterval: TimeInterval
    private var saveWorkItem: DispatchWorkItem?
    private var textSink: AnyCancellable?

    public init(
        storage: NotesScratchpadStoring = FileNotesScratchpadStore(),
        debounceInterval: TimeInterval = 0.35
    ) {
        self.storage = storage
        self.debounceInterval = debounceInterval
    }

    public func start() {
        guard textSink == nil else { return }
        let loaded = storage.loadText()
        applyText(loaded, persist: false)
        textSink = $text
            .dropFirst()
            .sink { [weak self] value in
                self?.applyCounts(for: value)
                self?.scheduleSave()
            }
    }

    public func stop() {
        textSink?.cancel()
        textSink = nil
        flushSave()
    }

    public func compactContent() -> some View {
        NotesCompactView(module: self)
    }

    public func expandedContent() -> some View {
        NotesExpandedView(module: self)
    }

    func updateText(_ newValue: String) {
        text = newValue
    }

    func copyToPasteboard() {
        guard !text.isEmpty else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    func clearNotes() {
        applyText("", persist: true)
    }

    private func applyText(_ value: String, persist: Bool) {
        text = value
        applyCounts(for: value)
        if persist {
            flushSave()
        }
    }

    private func applyCounts(for value: String) {
        characterCount = NotesTextStats.characterCount(for: value)
        wordCount = NotesTextStats.wordCount(for: value)
    }

    private func scheduleSave() {
        saveWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.storage.saveText(self.text)
        }
        saveWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + debounceInterval, execute: item)
    }

    private func flushSave() {
        saveWorkItem?.cancel()
        saveWorkItem = nil
        storage.saveText(text)
    }
}