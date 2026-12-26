import Combine
import Foundation
import SwiftUI

public final class WindowUndoModule: MorganizerModule {
    public let id = "window-undo"
    public let title = "Undo"
    public let systemImage = "macwindow"
    @Published public var isEnabled = true
    public var runsOutsideExpandedIsland: Bool { true }

    @Published private(set) var entries: [ClosedWindowEntry] = []
    @Published private(set) var isAccessibilityTrusted = false

    private let system: WindowUndoSystemBridging
    private let hotkey: WindowUndoHotkeyRegistering
    private let historyLimit: Int
    private let clock: () -> Date
    private var isRunning = false
    private var recentWindowCloseAt: [String: Date] = [:]
    private let appQuitCoalesceInterval: TimeInterval = 1.0

    public init(
        system: WindowUndoSystemBridging = SystemWindowUndoBridge(),
        hotkey: WindowUndoHotkeyRegistering = WindowUndoCarbonHotkey(),
        historyLimit: Int = WindowUndoHistoryLimits.maximumCount,
        clock: @escaping () -> Date = Date.init
    ) {
        self.system = system
        self.hotkey = hotkey
        self.historyLimit = max(1, historyLimit)
        self.clock = clock
        hotkey.onPressed = { [weak self] in
            self?.reopenLast()
        }
    }

    public var lastClosedPreview: String? {
        entries.first.map { entry in
            if entry.kind == .application {
                return entry.appName
            }
            return "\(entry.appName) · \(entry.displayTitle)"
        }
    }

    public func start() {
        guard !isRunning else { return }
        isRunning = true
        refreshAccessibilityStatus()
        system.startMonitoring { [weak self] capture in
            self?.ingest(capture)
        }
        hotkey.register()
    }

    public func stop() {
        isRunning = false
        hotkey.unregister()
        system.stopMonitoring()
    }

    public func compactContent() -> some View {
        WindowUndoCompactView(module: self)
    }

    public func expandedContent() -> some View {
        WindowUndoExpandedView(module: self)
    }

    public func settingsContent() -> some View {
        WindowUndoSettingsView(module: self)
    }

    func refreshAccessibilityStatus() {
        let trusted = system.isAccessibilityTrusted
        guard trusted != isAccessibilityTrusted else { return }
        isAccessibilityTrusted = trusted
    }

    func openAccessibilitySettings() {
        system.openAccessibilitySettings()
        refreshAccessibilityStatus()
    }

    func ingest(_ capture: WindowUndoCapture) {
        refreshAccessibilityStatus()
        if capture.kind == .application, shouldSkipAppQuit(capture) {
            return
        }
        if isDuplicate(of: capture) {
            return
        }
        if capture.kind == .window {
            recentWindowCloseAt[capture.bundleIdentifier] = clock()
        }
        let entry = ClosedWindowEntry(
            appName: capture.appName,
            bundleIdentifier: capture.bundleIdentifier,
            windowTitle: capture.windowTitle,
            documentURL: capture.documentURL,
            processIdentifier: capture.processIdentifier,
            kind: capture.kind,
            closedAt: clock()
        )
        entries.insert(entry, at: 0)
        trimHistory()
    }

    func reopenLast() {
        guard let entry = entries.first else { return }
        reopen(id: entry.id)
    }

    func reopen(id: UUID) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
        let entry = entries[index]
        guard system.reopen(entry) else { return }
        entries.remove(at: index)
    }

    func removeEntry(id: UUID) {
        entries.removeAll { $0.id == id }
    }

    func clearHistory() {
        entries.removeAll()
        recentWindowCloseAt.removeAll()
    }

    private func isDuplicate(of capture: WindowUndoCapture) -> Bool {
        guard let latest = entries.first else { return false }
        return latest.bundleIdentifier == capture.bundleIdentifier
            && latest.windowTitle == capture.windowTitle
            && latest.documentURL == capture.documentURL
            && latest.kind == capture.kind
    }

    private func shouldSkipAppQuit(_ capture: WindowUndoCapture) -> Bool {
        guard let closedAt = recentWindowCloseAt[capture.bundleIdentifier] else { return false }
        return clock().timeIntervalSince(closedAt) <= appQuitCoalesceInterval
    }

    private func trimHistory() {
        if entries.count > historyLimit {
            entries = Array(entries.prefix(historyLimit))
        }
    }
}
