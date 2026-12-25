import AppKit
import Carbon
import SwiftUI

struct ClipboardSelection {
    var id: UUID?

    func selected(in entries: [ClipboardEntry]) -> ClipboardEntry? {
        entries.first { $0.id == id } ?? entries.first
    }

    mutating func move(_ offset: Int, in entries: [ClipboardEntry]) {
        guard !entries.isEmpty else { id = nil; return }
        let index = entries.firstIndex { $0.id == id } ?? 0
        id = entries[min(entries.count - 1, max(0, index + offset))].id
    }

    mutating func selectNeighbor(afterDeleting id: UUID, in entries: [ClipboardEntry]) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else {
            self.id = entries.first?.id
            return
        }
        let remaining = entries.enumerated().compactMap { $0.offset == index ? nil : $0.element }
        self.id = remaining.indices.contains(index) ? remaining[index].id : remaining.last?.id
    }
}

final class ClipboardSession: ObservableObject {
    @Published var query = "" {
        didSet { selection = ClipboardSelection() }
    }
    @Published var selection = ClipboardSelection()
    @Published var searchFocused = false
    @Published var searchFocusToken = 0

    func focusSearch() {
        searchFocused = true
        searchFocusToken += 1
    }

    func clearSearchKeepingFocus() {
        query = ""
        searchFocused = true
        searchFocusToken += 1
    }
}

final class ClipboardPanel: NSPanel {
    private weak var module: ClipboardModule?
    private var target: NSRunningApplication?
    private let session = ClipboardSession()
    private var outsideMonitor: Any?
    private var localMonitor: Any?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        level = .floating
        isFloatingPanel = true
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        appearance = NSAppearance(named: .darkAqua)
        title = "Clipboard History"
        isMovableByWindowBackground = false
    }

    func toggle(module: ClipboardModule) {
        if isVisible { dismiss(); return }
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) })
                ?? NSScreen.main else { return }
        target = NSWorkspace.shared.frontmostApplication
        self.module = module
        session.query = ""
        session.searchFocused = false
        session.selection = ClipboardSelection()
        let area = screen.visibleFrame
        let width = min(460, area.width - 32)
        let height = min(640, area.height - 32)
        let root = ClipboardHistoryView(module: module, session: session) { [weak self] entry, plain in
            self?.paste(entry, plain: plain)
        }
        let hosting = NSHostingView(rootView: root.frame(width: width, height: height))
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        contentView = hosting
        setFrame(NSRect(x: area.midX - width / 2, y: area.midY - height / 2,
                        width: width, height: height), display: true)
        makeKeyAndOrderFront(nil)
        makeFirstResponder(hosting)
        DispatchQueue.main.async { [weak self] in
            guard let self, self.isVisible else { return }
            self.makeFirstResponder(self.contentView)
        }
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        outsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] _ in
            self?.dismiss()
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: clicks) { [weak self] event in
            if event.window !== self { self?.dismiss() }
            return event
        }
    }

    override func resignKey() {
        super.resignKey()
        if outsideMonitor != nil { dismiss() }
    }

    func dismiss() {
        if let outsideMonitor { NSEvent.removeMonitor(outsideMonitor) }
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
        outsideMonitor = nil
        localMonitor = nil
        target = nil
        session.searchFocused = false
        orderOut(nil)
        contentView = nil
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
        if event.type == .keyDown, event.charactersIgnoringModifiers?.lowercased() == "p",
           modifiers == .command {
            if let module, let entry = session.selection.selected(in: module.results(for: session.query)) {
                paste(entry, plain: true)
            }
            return true
        }
        if event.type == .keyDown,
           (event.charactersIgnoringModifiers?.lowercased() == "d" && modifiers == .command)
            || (event.charactersIgnoringModifiers?.lowercased() == "p" && modifiers == [.command, .shift]) {
            if let module {
                togglePinSelected(from: module.results(for: session.query), module: module)
            }
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    override func sendEvent(_ event: NSEvent) {
        guard event.type == .keyDown, let module,
              (firstResponder as? NSTextView)?.hasMarkedText() != true else {
            super.sendEvent(event)
            return
        }
        let entries = module.results(for: session.query)
        let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
        switch Int(event.keyCode) {
        case kVK_Escape:
            handleEscape()
        case kVK_UpArrow:
            session.selection.move(-1, in: entries)
        case kVK_DownArrow:
            session.selection.move(1, in: entries)
        case kVK_Return, kVK_ANSI_KeypadEnter:
            if let entry = session.selection.selected(in: entries) {
                paste(entry, plain: event.modifierFlags.contains(.shift))
            }
        case kVK_ANSI_D where modifiers == .command:
            togglePinSelected(from: entries, module: module)
        case kVK_ANSI_P where modifiers == [.command, .shift]:
            togglePinSelected(from: entries, module: module)
        case kVK_Delete, kVK_ForwardDelete:
            if session.searchFocused {
                super.sendEvent(event)
            } else if modifiers.isEmpty {
                deleteSelected(from: entries, module: module)
            } else {
                super.sendEvent(event)
            }
        default:
            if shouldFocusSearch(event, modifiers: modifiers) {
                session.focusSearch()
            } else {
                super.sendEvent(event)
            }
        }
    }

    private func handleEscape() {
        if session.searchFocused, !session.query.isEmpty {
            session.clearSearchKeepingFocus()
            return
        }
        dismiss()
    }

    private func shouldFocusSearch(_ event: NSEvent, modifiers: NSEvent.ModifierFlags) -> Bool {
        guard !session.searchFocused, modifiers.isEmpty else { return false }
        let characters = event.charactersIgnoringModifiers?.lowercased()
        return characters == "s" || characters == "/"
    }

    private func deleteSelected(from entries: [ClipboardEntry], module: ClipboardModule) {
        guard let entry = session.selection.selected(in: entries) else { return }
        session.selection.selectNeighbor(afterDeleting: entry.id, in: entries)
        module.deleteEntry(id: entry.id)
    }

    private func togglePinSelected(from entries: [ClipboardEntry], module: ClipboardModule) {
        guard let entry = session.selection.selected(in: entries) else { return }
        module.togglePin(id: entry.id)
        session.selection.id = entry.id
    }

    private func paste(_ entry: ClipboardEntry, plain: Bool) {
        guard module?.copyBack(id: entry.id, plain: plain) == true else {
            NSSound.beep()
            return
        }
        let destination = target
        dismiss()
        guard let destination, !destination.isTerminated else { return }
        destination.activate(options: [])
        guard AXIsProcessTrusted() else { return }
        let change = NSPasteboard.general.changeCount
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
            guard self?.isVisible == false, destination.isActive,
                  NSPasteboard.general.changeCount == change,
                  let down = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true),
                  let up = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false)
            else { return }
            for event in [down, up] {
                event.flags = .maskCommand
                event.postToPid(destination.processIdentifier)
            }
        }
    }
}
