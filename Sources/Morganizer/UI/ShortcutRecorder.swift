import AppKit
import SwiftUI

/// Click-to-record control for a global shortcut. Escape cancels recording.
public struct ShortcutRecorder: View {
    public let shortcut: KeyboardShortcut
    public var onRecordingChanged: ((Bool) -> Void)?
    public var onRejected: ((String) -> Void)?
    public var onCommit: (KeyboardShortcut) -> Void

    @State private var isRecording = false
    @State private var previewModifiers: UInt32 = 0
    @State private var sessionID = UUID()
    @StateObject private var session = ShortcutRecorderSession()

    public init(
        shortcut: KeyboardShortcut,
        onRecordingChanged: ((Bool) -> Void)? = nil,
        onRejected: ((String) -> Void)? = nil,
        onCommit: @escaping (KeyboardShortcut) -> Void
    ) {
        self.shortcut = shortcut
        self.onRecordingChanged = onRecordingChanged
        self.onRejected = onRejected
        self.onCommit = onCommit
    }

    public var body: some View {
        Button(action: toggleRecording) {
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(isRecording ? Color.accentColor : Color.primary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .frame(minWidth: 92)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 5))
        }
        .buttonStyle(.plain)
        .help(isRecording ? "Press a shortcut, or Escape to cancel" : "Click to record a new shortcut")
        .accessibilityLabel(isRecording ? "Recording shortcut" : "Shortcut \(shortcut.displayString)")
        .onDisappear { stopRecording() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in
            stopRecording()
        }
    }

    private var label: String {
        if isRecording {
            let preview = KeyboardShortcut(keyCode: 0, modifiers: previewModifiers).modifierDisplayString
            return preview.isEmpty ? "Type shortcut" : preview
        }
        return shortcut.displayString
    }

    private func toggleRecording() {
        if isRecording {
            stopRecording()
        } else {
            startRecording()
        }
    }

    private func startRecording() {
        ShortcutRecordingCoordinator.shared.begin(id: sessionID) {
            stopRecording()
        }
        previewModifiers = 0
        isRecording = true
        onRecordingChanged?(true)
        session.start { event in
            handle(event)
        }
    }

    private func stopRecording() {
        guard isRecording else { return }
        session.stop()
        ShortcutRecordingCoordinator.shared.end(id: sessionID)
        isRecording = false
        previewModifiers = 0
        onRecordingChanged?(false)
    }

    private func handle(_ event: NSEvent) -> NSEvent? {
        if event.type == .flagsChanged {
            previewModifiers = KeyboardShortcut.carbonModifiers(from: event.modifierFlags)
            return nil
        }
        guard event.type == .keyDown else { return event }
        if event.keyCode == UInt16(KeyboardShortcut.escapeKeyCode) {
            stopRecording()
            return nil
        }
        let candidate = KeyboardShortcut(keyCode: event.keyCode, cocoaModifiers: event.modifierFlags)
        guard candidate.hasRequiredModifier else {
            onRejected?("Use Control, Option, or Command.")
            return nil
        }
        stopRecording()
        onCommit(candidate)
        return nil
    }
}

@MainActor
private final class ShortcutRecorderSession: ObservableObject {
    private var monitor: Any?

    func start(handler: @escaping (NSEvent) -> NSEvent?) {
        stop()
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { event in
            handler(event)
        }
    }

    func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }
}

@MainActor
private final class ShortcutRecordingCoordinator {
    static let shared = ShortcutRecordingCoordinator()

    private var activeID: UUID?
    private var cancelActive: (() -> Void)?

    func begin(id: UUID, cancel: @escaping () -> Void) {
        if activeID != id {
            cancelActive?()
        }
        activeID = id
        cancelActive = cancel
    }

    func end(id: UUID) {
        guard activeID == id else { return }
        activeID = nil
        cancelActive = nil
    }
}
