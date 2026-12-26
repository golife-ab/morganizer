import AppKit
import Carbon
import Combine
import Foundation
import SwiftUI

public final class ClipboardModule: MorganizerModule {
    public let id = "clipboard"
    public let title = "Clipboard"
    public let systemImage = "doc.on.doc"
    @Published public var isEnabled = true
    public var runsOutsideExpandedIsland: Bool { true }

    @Published private(set) var entries: [ClipboardEntry] = []
    @Published public var searchQuery = ""
    @Published var shortcutEnabled: Bool {
        didSet {
            defaults.set(shortcutEnabled, forKey: Self.shortcutKey)
            updateShortcut()
        }
    }
    @Published var excludedApps: [String] {
        didSet { defaults.set(excludedApps, forKey: Self.exclusionsKey) }
    }
    @Published public var maxHistoryCount: Int {
        didSet {
            let clamped = Self.clampMaxHistory(maxHistoryCount)
            if clamped != maxHistoryCount {
                maxHistoryCount = clamped
            }
            defaults.set(maxHistoryCount, forKey: Self.maxHistoryDefaultsKey)
            trimHistory()
        }
    }

    public static let defaultPollInterval: TimeInterval = 1.0

    private let pasteboard: PasteboardReading
    private let defaults: UserDefaults
    private let lifecycle: LifecycleObserver
    private var pollTimer: RepeatingTimer?
    private let pollInterval: TimeInterval
    private var lastObservedChangeCount: Int
    private let hotkey = GlobalHotkey(signature: 0x4D52_4342) // MRCB
    private var panel: ClipboardPanel?
    private var activationObserver: AnyCancellable?
    private var previousSource: ClipboardSource?
    var currentSource = ClipboardSource.frontmost

    private static let shortcutKey = "se.golife.morganizer.module.clipboard.shortcut"
    private static let exclusionsKey = "se.golife.morganizer.module.clipboard.exclusions"
    private static let maxHistoryDefaultsKey = "se.golife.morganizer.module.clipboard.maxHistory"

    public init(
        pasteboard: PasteboardReading = SystemPasteboardReader(),
        defaults: UserDefaults = .standard,
        pollInterval: TimeInterval = ClipboardModule.defaultPollInterval,
        lifecycle: LifecycleObserver = .shared
    ) {
        self.pasteboard = pasteboard
        self.defaults = defaults
        self.lifecycle = lifecycle
        self.pollInterval = pollInterval
        shortcutEnabled = defaults.object(forKey: Self.shortcutKey) as? Bool ?? true
        excludedApps = defaults.stringArray(forKey: Self.exclusionsKey) ?? []
        lastObservedChangeCount = pasteboard.changeCount
        let stored = defaults.integer(forKey: Self.maxHistoryDefaultsKey)
        if stored > 0 {
            maxHistoryCount = Self.clampMaxHistory(stored)
        } else {
            maxHistoryCount = ClipboardHistoryLimits.defaultMaxCount
        }
    }

    public var filteredEntries: [ClipboardEntry] {
        results(for: searchQuery)
    }

    func results(for search: String) -> [ClipboardEntry] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        let base: [ClipboardEntry]
        if query.isEmpty {
            base = entries
        } else {
            base = entries.filter {
                $0.text.localizedCaseInsensitiveContains(query) ||
                    $0.source.name?.localizedCaseInsensitiveContains(query) == true ||
                    $0.source.windowTitle?.localizedCaseInsensitiveContains(query) == true
            }
        }
        let pinned = base.filter(\.isPinned).sorted { $0.capturedAt > $1.capturedAt }
        let unpinned = base.filter { !$0.isPinned }.sorted { $0.capturedAt > $1.capturedAt }
        return pinned + unpinned
    }

    public var latestPreview: String? {
        entries.first(where: { !$0.text.isEmpty })?.text
    }

    var idlePollInterval: TimeInterval { pollInterval }

    public func start() {
        guard pollTimer == nil else { return }
        lastObservedChangeCount = pasteboard.changeCount
        pollTimer = RepeatingTimer.schedule(interval: pollInterval, lifecycle: lifecycle) { [weak self] in
            self?.pollPasteboard()
        }
        previousSource = currentSource()
        activationObserver = NSWorkspace.shared.notificationCenter
            .publisher(for: NSWorkspace.didActivateApplicationNotification)
            .sink { [weak self] notification in
                guard let self,
                      let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                else { return }
                let incoming = ClipboardSource.capture(from: app)
                self.pollPasteboard(source: incoming, outgoing: self.previousSource)
            }
        updateShortcut()
        pollPasteboard()
    }

    public func stop() {
        pollTimer?.invalidate()
        pollTimer = nil
        activationObserver = nil
        updateShortcut()
    }

    private func updateShortcut() {
        guard shortcutEnabled, pollTimer != nil else {
            hotkey.unregister()
            MainActor.assumeIsolated { panel?.dismiss() }
            panel = nil
            return
        }
        hotkey.onPressed = { [weak self] in
            guard let self, self.shortcutEnabled, self.pollTimer != nil else { return }
            self.pollPasteboard()
            MainActor.assumeIsolated {
                if self.panel == nil { self.panel = ClipboardPanel() }
                self.panel?.toggle(module: self)
            }
        }
        hotkey.register(keyCode: UInt32(kVK_ANSI_V), modifiers: UInt32(cmdKey | shiftKey))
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
        guard pasteboard.changeCount != lastObservedChangeCount else { return }
        let source = currentSource()
        pollPasteboard(source: source, outgoing: nil)
    }

    private func pollPasteboard(source: ClipboardSource, outgoing: ClipboardSource?) {
        defer { previousSource = source }
        let current = pasteboard.changeCount
        guard current != lastObservedChangeCount else { return }
        lastObservedChangeCount = current
        // A pending change on activation may still belong to the outgoing app.
        guard !isExcluded(source), !isExcluded(previousSource),
              let payload = PasteboardContentPolicy.capture(from: pasteboard),
              pasteboard.changeCount == current else { return }
        let recorded = (outgoing ?? source).attachingFocusedWindowTitle()
        append(ClipboardEntry(payload: payload, source: recorded))
    }

    private func isExcluded(_ source: ClipboardSource?) -> Bool {
        guard let id = source?.bundleID else { return source != nil && !excludedApps.isEmpty }
        return excludedApps.contains { $0.caseInsensitiveCompare(id) == .orderedSame }
    }

    func appendEntry(text: String) {
        append(ClipboardEntry(text: text))
    }

    private func append(_ entry: ClipboardEntry) {
        guard entry.payload.byteCount <= ClipboardHistoryLimits.maxItemBytes else { return }
        if let last = entries.first, last.payload == entry.payload, last.source == entry.source { return }
        entries.insert(entry, at: 0)
        trimHistory()
    }

    func togglePin(id: UUID) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[index].isPinned.toggle()
        sortEntriesForStorage()
    }

    func deleteEntry(id: UUID) {
        entries.removeAll { $0.id == id }
        trimHistory()
    }

    @discardableResult
    func copyBack(id: UUID, plain: Bool = false) -> Bool {
        guard let entry = entries.first(where: { $0.id == id }),
              let payload = plain ? entry.payload.plain : entry.payload,
              pasteboard.write(payload) else { return false }
        lastObservedChangeCount = pasteboard.changeCount
        return true
    }

    func clearUnpinnedHistory() {
        entries.removeAll { !$0.isPinned }
    }

    func clearAllHistory() {
        entries.removeAll()
    }

    func trimHistory() {
        var remaining = ClipboardHistoryLimits.maxTotalBytes
        for entry in entries where entry.isPinned { remaining -= entry.payload.byteCount }
        var count = 0
        entries.removeAll { entry in
            guard !entry.isPinned else { return false }
            let size = entry.payload.byteCount
            guard count < maxHistoryCount, size <= remaining else { return true }
            count += 1
            remaining -= size
            return false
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