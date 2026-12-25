import AppKit
import SwiftUI
import XCTest
@testable import MorganizerLib

private final class MockNotesScratchpadStore: NotesScratchpadStoring {
    private(set) var savedText: String?
    var storedText = ""

    func loadText() -> String {
        savedText ?? storedText
    }

    func saveText(_ text: String) {
        savedText = text
        storedText = text
    }
}

final class NotesTextStatsTests: XCTestCase {
    func testCharacterCount() {
        XCTAssertEqual(NotesTextStats.characterCount(for: ""), 0)
        XCTAssertEqual(NotesTextStats.characterCount(for: "hello"), 5)
        XCTAssertEqual(NotesTextStats.characterCount(for: "café"), 4)
    }

    func testWordCount() {
        XCTAssertEqual(NotesTextStats.wordCount(for: ""), 0)
        XCTAssertEqual(NotesTextStats.wordCount(for: "   "), 0)
        XCTAssertEqual(NotesTextStats.wordCount(for: "one two three"), 3)
        XCTAssertEqual(NotesTextStats.wordCount(for: "  spaced\twords\nhere  "), 3)
    }
}

final class FileNotesScratchpadStoreTests: XCTestCase {
    func testRoundTripInTemporaryDirectory() {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("notes.\(UUID().uuidString)", isDirectory: true)
        let store = FileNotesScratchpadStore(directoryURL: folder)
        XCTAssertEqual(store.loadText(), "")
        store.saveText("persisted line")
        XCTAssertEqual(store.loadText(), "persisted line")
        try? FileManager.default.removeItem(at: folder)
    }
}

final class NotesModuleTests: XCTestCase {
    func testStartLoadsAndStopFlushes() {
        let store = MockNotesScratchpadStore()
        store.storedText = "from disk"
        let module = NotesModule(storage: store, debounceInterval: 0.05)
        module.start()
        XCTAssertEqual(module.text, "from disk")
        module.updateText("updated")
        module.stop()
        XCTAssertEqual(store.savedText, "updated")
    }

    func testDebounceDelaysSave() {
        let store = MockNotesScratchpadStore()
        let module = NotesModule(storage: store, debounceInterval: 0.2)
        module.start()
        module.updateText("draft")
        XCTAssertNil(store.savedText)
        let done = expectation(description: "debounced save")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            XCTAssertEqual(store.savedText, "draft")
            done.fulfill()
        }
        wait(for: [done], timeout: 1)
        module.stop()
    }

    func testClearResetsCounts() {
        let store = MockNotesScratchpadStore()
        let module = NotesModule(storage: store, debounceInterval: 0.05)
        module.start()
        module.updateText("hello world")
        module.clearNotes()
        XCTAssertEqual(module.text, "")
        XCTAssertEqual(module.wordCount, 0)
        XCTAssertEqual(module.characterCount, 0)
        module.stop()
    }

    func testCountsTrackTyping() {
        let module = NotesModule(storage: MockNotesScratchpadStore(), debounceInterval: 10)
        module.start()
        module.updateText("alpha beta")
        XCTAssertEqual(module.wordCount, 2)
        XCTAssertEqual(module.characterCount, 10)
        module.stop()
    }

    func testCopyToPasteboardRequiresContent() {
        NSPasteboard.general.clearContents()
        let module = NotesModule(storage: MockNotesScratchpadStore())
        module.start()
        module.copyToPasteboard()
        XCTAssertNil(NSPasteboard.general.string(forType: .string))
        module.updateText("copy me")
        module.copyToPasteboard()
        XCTAssertEqual(NSPasteboard.general.string(forType: .string), "copy me")
        module.stop()
    }

    func testConformsToModuleContract() {
        let module = NotesModule()
        XCTAssertEqual(module.id, "notes")
        XCTAssertEqual(module.title, "Notes")
        _ = module.compactContent()
        _ = module.expandedContent()
    }

    func testStartIdempotent() {
        let store = MockNotesScratchpadStore()
        store.storedText = "once"
        let module = NotesModule(storage: store)
        module.start()
        module.start()
        module.updateText("twice")
        module.stop()
        XCTAssertEqual(store.savedText, "twice")
    }
}