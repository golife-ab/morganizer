import AppKit
import Combine
import Foundation
import SwiftUI

public final class ClipboardModule: MorganizerModule {
    public let id = "clipboard"
    public let title = "Clipboard"
    public let systemImage = "doc.on.doc"
    @Published public var isEnabled = true

    @Published private(set) var entries: [ClipboardEntry] = []
    @Published public var searchQuery = ""
    @Published public var maxHistoryCount: Int {
        didSet {
            let clamped = Self.clampMaxHistory(maxHistoryCount)
            if clamped != maxHistoryCount {
                maxHistoryCount = clamped
                return
            }
            defaults.set(maxHistoryCount, forKey: Self.maxHistoryDefaultsKey)
            trimHistory()
        }
    }

    private let pasteboard: PasteboardReading
    private let defaults: UserDefaults
    private var pollTimer: Timer?
    private let pollInterval: TimeInterval
    private var lastObservedChangeCount: Int

    private static let maxHistoryDefaultsKey = "se.golife.morganizer.module.clipboard.maxHistory"

    public init(
        pasteboard: PasteboardReading = SystemPasteboardReader(),
        defaults: UserDefaults = .standard,
        pollInterval: TimeInterval = 0.5
    ) {
        self.pasteboard = pasteboard
        self.defaults = defaults
        self.pollInterval = pollInterval
        lastObservedChangeCount = pasteboard.changeCount
        let stored = defaults.integer(forKey: Self.maxHistoryDefaultsKey)
        if stored > 0 {
            maxHistoryCount = Self.clampMaxHistory(stored)
        } else {
            maxHistoryCount = ClipboardHistoryLimits.defaultMaxCount
        }
    }

    public var filteredEntries: [ClipboardEntry] {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let base: [ClipboardEntry]
        if query.isEmpty {
            base = entries
        } else {
            base = entries.filter { $0.text.localizedCaseInsensitiveContains(query) }
        }
        let pinned = base.filter(\.isPinned).sorted { $0.capturedAt > $1.capturedAt }
        let unpinned = base.filter { !$0.isPinned }.sorted { $0.capturedAt > $1.capturedAt }
        return pinned + unpinned
    }

    public var latestPreview: String? {
        entries.first(where: { !$0.text.isEmpty })?.text
    }

    public func start() {
        guard pollTimer == nil else { return }
        lastObservedChangeCount = pasteboard.changeCount
        let timer = Timer.scheduledTimer(withTimeInterval: pollInterval, repeats: true) { [weak self] _ in
            self?.pollPasteboard()
        }
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
        pollPasteboard()
    }

    public func stop() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    public func compactContent() -> some View {
        ClipboardCompactView(module: self)
    }

    public func expandedContent() -> some View {
        ClipboardExpandedView(module: self)
    }

    public func settingsContent() -> some View {
        ClipboardSettingsView(module: self)
    }

    func pollPasteboard() {
        let current = pasteboard.changeCount
        guard current != lastObservedChangeCount else { return }
        lastObservedChangeCount = current
        ingestFromPasteboard()
    }

    func ingestFromPasteboard() {
        guard !PasteboardContentPolicy.shouldSkip(types: pasteboard.types) else { return }
        guard let text = PasteboardContentPolicy.extractText(from: pasteboard) else { return }
        appendEntry(text: text)
    }

    func appendEntry(text: String) {
        if entries.first?.text == text { return }
        entries.insert(ClipboardEntry(text: text), at: 0)
        trimHistory()
    }

    func togglePin(id: UUID) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[index].isPinned.toggle()
        sortEntriesForStorage()
    }

    func copyBack(id: UUID) {
        guard let entry = entries.first(where: { $0.id == id }) else { return }
        pasteboard.setString(entry.text, forType: .string)
        lastObservedChangeCount = pasteboard.changeCount
    }

    func clearUnpinnedHistory() {
        entries.removeAll { !$0.isPinned }
    }

    func clearAllHistory() {
        entries.removeAll()
    }

    func trimHistory() {
        var unpinnedCount = entries.filter { !$0.isPinned }.count
        guard unpinnedCount > maxHistoryCount else { return }
        var index = entries.count - 1
        while index >= 0, unpinnedCount > maxHistoryCount {
            if !entries[index].isPinned {
                entries.remove(at: index)
                unpinnedCount -= 1
            }
            index -= 1
        }
    }

    private func sortEntriesForStorage() {
        let pinned = entries.filter(\.isPinned).sorted { $0.capturedAt > $1.capturedAt }
        let unpinned = entries.filter { !$0.isPinned }.sorted { $0.capturedAt > $1.capturedAt }
        entries = pinned + unpinned
    }

    private static func clampMaxHistory(_ value: Int) -> Int {
        min(ClipboardHistoryLimits.maximumCount, max(ClipboardHistoryLimits.minimumCount, value))
    }
}