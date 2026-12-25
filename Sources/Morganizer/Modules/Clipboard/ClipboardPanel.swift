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
}

final class ClipboardSession: ObservableObject {
    @Published var query = "" {
        didSet { selection = ClipboardSelection() }
    }
    @Published var selection = ClipboardSelection()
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
        hasShadow = true
        appearance = NSAppearance(named: .darkAqua)
        title = "Clipboard History"
    }

    func toggle(module: ClipboardModule) {
        if isVisible { dismiss(); return }
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) })
                ?? NSScreen.main else { return }
        target = NSWorkspace.shared.frontmostApplication
        self.module = module
        session.query = ""
        let area = screen.visibleFrame
        let width = min(760, area.width - 32)
        let height = min(460, area.height - 32)
        let root = ClipboardHistoryView(module: module, session: session) { [weak self] entry, plain in
            self?.paste(entry, plain: plain)
        }
        contentView = NSHostingView(rootView: root.frame(width: width, height: height))
        setFrame(NSRect(x: area.midX - width / 2, y: area.midY - height / 2,
                        width: width, height: height), display: true)
        makeKeyAndOrderFront(nil)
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
        orderOut(nil)
        contentView = nil
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.type == .keyDown, event.charactersIgnoringModifiers?.lowercased() == "p",
           event.modifierFlags.intersection([.command, .control, .option, .shift]) == .command {
            if let module, let entry = session.selection.selected(in: module.results(for: session.query)) {
                paste(entry, plain: true)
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
        switch Int(event.keyCode) {
        case kVK_Escape: dismiss()
        case kVK_UpArrow: session.selection.move(-1, in: entries)
        case kVK_DownArrow: session.selection.move(1, in: entries)
        case kVK_Return, kVK_ANSI_KeypadEnter:
            if let entry = session.selection.selected(in: entries) {
                paste(entry, plain: event.modifierFlags.contains(.shift))
            }
        default: super.sendEvent(event)
        }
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

private struct ClipboardHistoryView: View {
    @ObservedObject var module: ClipboardModule
    @ObservedObject var session: ClipboardSession
    let paste: (ClipboardEntry, Bool) -> Void
    @FocusState private var searching: Bool

    var body: some View {
        let entries = module.results(for: session.query)
        let selected = session.selection.selected(in: entries)
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass")
                TextField("Search clips, files or apps", text: $session.query)
                    .textFieldStyle(.plain)
                    .focused($searching)
                Text("Clipboard History").font(.callout).foregroundStyle(.secondary)
            }
            .font(.title3)
            .padding(18)
            Divider()
            if let selected {
                HStack(spacing: 0) {
                    list(entries, selected: selected)
                    Divider()
                    preview(selected)
                        .padding(16)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else {
                ContentUnavailableView(
                    session.query.isEmpty ? "No clips yet" : "No matches",
                    systemImage: "doc.on.clipboard",
                    description: Text(session.query.isEmpty ? "Copy text, images or files to get started." : "Try another search.")
                )
            }
            Divider()
            HStack(spacing: 16) {
                Text("↑ ↓  Navigate")
                Text("Esc  Close")
                Spacer()
                Button("Plain text  ⇧↩  /  ⌘P") {
                    if let selected { paste(selected, true) }
                }
                .disabled(selected?.payload.plain == nil)
                Button("Paste  ↩") {
                    if let selected { paste(selected, false) }
                }
                .buttonStyle(.borderedProminent)
                .disabled(selected == nil)
            }
            .padding(14)
        }
        .background(.ultraThinMaterial, in: shape)
        .morganizerGlass(in: shape)
        .preferredColorScheme(.dark)
        .onAppear { searching = true }
    }

    private func list(_ entries: [ClipboardEntry], selected: ClipboardEntry) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(entries) { entry in
                        Button {
                            session.selection.id = entry.id
                            searching = true
                        } label: {
                            HStack(spacing: 10) {
                                ClipboardIcon(entry: entry)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(String(entry.text.prefix(160))).fontWeight(.medium)
                                    HStack {
                                        if let name = entry.source.name { Text(name) }
                                        Text(entry.capturedAt, style: .time)
                                    }
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if entry.isPinned { Image(systemName: "pin.fill") }
                            }
                            .lineLimit(1)
                            .padding(10)
                            .background(selected.id == entry.id ? Color.accentColor.opacity(0.55) : .clear,
                                        in: RoundedRectangle(cornerRadius: 10))
                            .morganizerGlassRow(interactive: true)
                        }
                        .buttonStyle(.plain)
                        .id(entry.id)
                    }
                }
                .padding(8)
            }
            .onChange(of: selected.id) { _, id in proxy.scrollTo(id) }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private func preview(_ entry: ClipboardEntry) -> some View {
        switch entry.payload {
        case .image:
            ClipboardImage(entry: entry, maxPixels: 720)
        default:
            ScrollView {
                Text(entry.payload.plain?.label ?? entry.text)
                    .font(.body)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .id(entry.id)
        }
    }
}
