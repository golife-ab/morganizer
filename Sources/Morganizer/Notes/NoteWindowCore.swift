import AppKit
import SwiftUI
import UniformTypeIdentifiers


final class NotePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func cancelOperation(_ sender: Any?) { NoteWindow.shared.hide() }
    /// There's no menu bar behind this window, so it handles the usual keys itself.
    override func performKeyEquivalent(with e: NSEvent) -> Bool {
        guard e.type == .keyDown, e.modifierFlags.intersection([.command, .control, .option]) == .command, let k = e.charactersIgnoringModifiers?.lowercased() else { return super.performKeyEquivalent(with: e) }
        let shift = e.modifierFlags.contains(.shift), text = NoteWindow.shared.text
        func send(_ s: Selector) -> Bool { NSApp.sendAction(s, to: nil, from: self) }
        switch k {
        case "c": return send(#selector(NSText.copy(_:)))
        case "x": return send(#selector(NSText.cut(_:)))
        case "v": return send(#selector(NSText.paste(_:)))
        case "a": return send(#selector(NSText.selectAll(_:)))
        case "z": if shift { firstResponder?.undoManager?.redo() } else { firstResponder?.undoManager?.undo() }; return true
        case "b": text.toggle(.bold); return true
        case "i": text.toggle(.italic); return true
        case "u": text.underline(nil); return true
        case "n": NotesModel.shared.new(); makeFirstResponder(text); return true
        case "\\": withAnimation(Motion.pick(Motion.smooth)) { NotesModel.shared.sidebar.toggle() }; return true
        case "w": NoteWindow.shared.hide(); return true
        default: return super.performKeyEquivalent(with: e)
        }
    }
}

@MainActor
final class NoteWindow {
    static let shared = NoteWindow()
    private var panel: NotePanel?
    private var hidden = Date()
    let text = NoteTextView.make()

    var isKey: Bool { panel?.isVisible == true && panel?.isKeyWindow == true }

    /// Fading out. A press during that time brings the note straight back.
    private var leaving = false

    /// Puts the note away only when it's in front of you and being typed in. Anything else, such as a
    /// note left on another desktop or behind a full screen app, brings it to you.
    func toggle() { isKey && !leaving && panel?.inSight == true ? hide() : show() }

    private func focus() { panel?.orderFrontRegardless(); panel?.makeKey(); panel?.makeFirstResponder(text) }

    func show(resume: Bool = false) { Unlock.shared.open(.notes) { self.present(resume: resume) } }

    private func present(resume: Bool) {
        let m = NotesModel.shared
        if panel == nil { make() }
        guard let panel else { return }
        Tips.used("note")
        let back = leaving
        leaving = false
        if back { focus(); panel.animator().alphaValue = 1 }
        else if !panel.isVisible {
            let fresh = !resume && (P.defaults.string(forKey: "notesStart") ?? "new") == "new" && Date().timeIntervalSince(hidden) > 300
            if fresh, !NoteHTML.blank(m.current.lines) { m.new() } else { Task { await m.catchUp() } }
            if !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(panel.frame.insetBy(dx: 60, dy: 60)) }) { place(panel) }
            panel.alphaValue = 0
            focus()
            NSAnimationContext.runAnimationGroup { $0.duration = Motion.reduceMotion ? 0 : 0.16; panel.animator().alphaValue = 1 }
        } else { focus() }
        if m.sidebar { Task { await m.refresh() } }
    }

    func hide() {
        guard let panel, panel.isVisible, !leaving else { return }
        leaving = true
        hidden = Date()
        NotesModel.shared.finish()
        NSAnimationContext.runAnimationGroup({ $0.duration = Motion.reduceMotion ? 0 : 0.12; panel.animator().alphaValue = 0 }) {
            MainActor.assumeIsolated { if self.leaving { self.leaving = false; panel.orderOut(nil); IslandController.shared?.passKeyboardOn() } }
        }
    }

    /// The clipboard window hands a clip over while the note is in use.
    func pasteClip() { focus(); text.paste(nil) }

    private func place(_ p: NSPanel) {
        let v = (NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        p.setFrame(CGRect(x: v.maxX - 480, y: v.maxY - 440, width: 440, height: 400), display: false)
    }

    private func make() {
        let p = NotePanel(contentRect: CGRect(x: 0, y: 0, width: 440, height: 400), styleMask: [.titled, .fullSizeContentView, .resizable, .nonactivatingPanel], backing: .buffered, defer: false)
        p.title = "Note"; p.titleVisibility = .hidden; p.titlebarAppearsTransparent = true
        for b in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] { p.standardWindowButton(b)?.isHidden = true }
        p.level = .floating; p.hidesOnDeactivate = false; p.isReleasedWhenClosed = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        p.isMovableByWindowBackground = true
        p.appearance = NSAppearance(named: .darkAqua)
        p.isOpaque = false; p.backgroundColor = .clear
        p.minSize = CGSize(width: 340, height: 240)
        let host = NSHostingView(rootView: NoteWindowView()); host.sizingOptions = []
        p.contentView = host
        place(p)
        p.setFrameUsingName("MorganizerNote"); p.setFrameAutosaveName("MorganizerNote")
        let m = NotesModel.shared
        m.show = { [text] in text.load($0, viewOnly: $1) }
        m.take = { [text] in text.lines }
        text.load(m.current.lines, viewOnly: m.current.viewOnly)
        panel = p
    }

    func addPicture() {
        let o = NSOpenPanel(); o.allowedContentTypes = [.image]; o.allowsMultipleSelection = true; o.level = .modalPanel
        o.begin { r in MainActor.assumeIsolated { if r == .OK { NoteWindow.shared.text.insert(images: o.urls.compactMap { try? Data(contentsOf: $0) }) }; NoteWindow.shared.focus() } }
    }

    /// Debug helper: render the note to a PNG.
    func snapshot(to path: String) {
        guard let v = panel?.contentView, let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { return }
        v.cacheDisplay(in: v.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    }
}

