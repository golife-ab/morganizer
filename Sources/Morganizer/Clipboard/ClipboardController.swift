// Clipboard history: a floating glass tray of everything you've copied.
//
// It is deliberately NOT part of the island. Press ⌃⌥V and a tray rises from
// the bottom of the screen; ← → to choose, ↩ to paste into the app you were
// using, type to search, Esc to close. Passwords from password managers and
// anything marked concealed are never recorded, and nothing is recorded while
// privacy mode is on.

import AppKit
import WebKit
import SwiftUI
import Observation
import UniformTypeIdentifiers
import ImageIO
import Vision


@MainActor
final class ClipboardController {
    static let shared = ClipboardController()
    fileprivate var panel: ClipboardPanel?
    private var keyMonitor: Any?
    private var resignObserver: NSObjectProtocol?
    private var previousApp: NSRunningApplication?
    fileprivate var shownAt = Date.distantPast
    /// The floating note was being typed in, so clips go there.
    private var intoNote = false
    private var clickMonitor: Any?
    /// Where it was put, and where it was dragged to since Morganizer started.
    private var placed = CGPoint.zero, dropped: CGPoint?
    /// Room for the board and its shadow.
    private let size = CGSize(width: ClipboardTray.size.width + 80, height: ClipboardTray.size.height + 90)

    /// Puts it away only when it can be seen. One left behind on another desktop counts as closed, so
    /// a press always does something.
    func toggle() {
        guard ClipboardModel.shared.visible else { return show() }
        guard panel?.inSight == true || Date().timeIntervalSince(shownAt) < 0.4 else { putAway(); return show() }
        hide()
    }

    /// Closes at once, without the animation, so it can open again where you are.
    private func putAway() {
        hide()
        ClipboardModel.shared.visible = false
        panel?.orderOut(nil)
    }

    /// Debug helper: render the tray to a PNG.
    func snapshot(to path: String) {
        guard let view = panel?.contentView, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        // Web pages draw outside the app, so they are photographed separately and laid on top.
        // A player that is still loading is there but see-through, so it is left out.
        guard let web = Self.web(in: view),
              !sequence(first: web as NSView, next: \.superview).contains(where: { $0.alphaValue < 0.5 || ($0.layer?.opacity ?? 1) < 0.5 }) else { return save(rep, path) }
        var r = web.convert(web.bounds, to: view)
        if view.isFlipped { r.origin.y = view.bounds.height - r.maxY }
        web.takeSnapshot(with: nil) { image, _ in
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
            image?.draw(in: r)
            NSGraphicsContext.restoreGraphicsState()
            self.save(rep, path)
        }
    }
    private func save(_ rep: NSBitmapImageRep, _ path: String) { try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path)) }
    private static func web(in v: NSView) -> WKWebView? {
        if let w = v as? WKWebView { return w }
        for s in v.subviews { if let w = web(in: s) { return w } }
        return nil
    }

    func show() {
        guard !ClipboardModel.shared.visible else { return }
        // Where to paste is settled before Touch ID asks, because asking takes the focus.
        let app = NSWorkspace.shared.frontmostApplication, note = NoteWindow.shared.isKey
        Unlock.shared.open(.clips) { self.present(from: app, note: note) }
    }

    private func present(from app: NSRunningApplication?, note: Bool) {
        let model = ClipboardModel.shared
        guard !model.visible else { return }
        Tips.used("clipboard")
        previousApp = app
        intoNote = note
        model.pasteInto = intoNote ? "Note" : previousApp?.localizedName
        shownAt = Date()
        if panel == nil { makePanel() }
        guard let panel else { return }
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main ?? NSScreen.screens[0]
        let visible = screen.visibleFrame
        // Where you last dragged it on this screen, or centred, a little above the middle.
        let y = min(visible.maxY - size.height, visible.midY - size.height / 2 + visible.height * 0.06)
        var at = CGPoint(x: (visible.midX - size.width / 2).rounded(), y: max(visible.minY, y).rounded())
        if let d = dropped, screen.frame.contains(CGPoint(x: d.x + size.width / 2, y: d.y + size.height / 2)) { at = d }
        placed = at
        panel.setFrame(CGRect(origin: at, size: size), display: false)
        model.query = ""; model.filter = .all; model.selection = 0; model.toast = nil; model.copied = nil; model.keysTookOver()
        panel.alphaValue = 1
        panel.orderFrontRegardless()
        panel.makeKey()
        withAnimation(Motion.pick(Motion.grow)) { model.visible = true }
        installKeys()
        // A click in any other app puts it away.
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { _ in MainActor.assumeIsolated { ClipboardController.shared.hide() } }
    }

    func hide() {
        let model = ClipboardModel.shared
        guard model.visible else { return }
        withAnimation(Motion.pick(Motion.shrink)) { model.visible = false }
        if let o = panel?.frame.origin, o != placed { dropped = o }
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor); self.clickMonitor = nil }
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor); self.keyMonitor = nil }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { [weak self] in
            guard let self, !ClipboardModel.shared.visible else { return }
            self.panel?.orderOut(nil)
            IslandController.shared?.passKeyboardOn()
            ClipboardModel.shared.forgetDeleted()
        }
    }

    private func makePanel() {
        let p = ClipboardPanel(contentRect: CGRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = .modalPanel
        p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        p.hidesOnDeactivate = false
        p.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: ClipboardTray())
        host.sizingOptions = []
        p.contentView = host
        panel = p
        resignObserver = NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: p, queue: .main) { _ in
            MainActor.assumeIsolated {
                // Clicking elsewhere closes the tray — unless Quick Look or a menu took focus.
                // Focus can flicker while the board appears; only a real click elsewhere counts.
                let c = ClipboardController.shared
                guard Date().timeIntervalSince(c.shownAt) > 0.6 else { c.panel?.makeKey(); return }
                if NSApp.keyWindow == nil || !(NSApp.keyWindow is ClipboardPanel) { c.hide() }
            }
        }
    }

    private func installKeys() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let handled = MainActor.assumeIsolated { ClipboardController.shared.handle(keyCode: Int(event.keyCode), command: event.modifierFlags.contains(.command), shift: event.modifierFlags.contains(.shift), characters: event.charactersIgnoringModifiers) }
            return handled ? nil : event
        }
    }

    private func handle(keyCode: Int, command cmd: Bool, shift: Bool, characters: String?) -> Bool {
        let model = ClipboardModel.shared
        guard model.visible else { return false }
        let list = model.filtered
        switch keyCode {
        case 53: // esc
            if !model.query.isEmpty { model.query = ""; return true }
            hide(); return true
        case 126: // ↑
            model.keysTookOver()
            withAnimation(Motion.snappy) { model.selection = max(0, model.selection - 1) }; return true
        case 125: // ↓
            model.keysTookOver()
            withAnimation(Motion.snappy) { model.selection = min(max(0, list.count - 1), model.selection + 1) }; return true
        case 36, 76: // return
            guard list.indices.contains(model.selection) else { return true }
            cmd ? copyOnly(list[model.selection]) : paste(list[model.selection]); return true
        case 48: // tab cycles the filter
            let all = ClipFilter.allCases
            let i = all.firstIndex(of: model.filter) ?? 0
            withAnimation(Motion.snappy) { model.filter = all[(i + (shift ? all.count - 1 : 1)) % all.count]; model.selection = 0 }
            return true
        case 49 where model.query.isEmpty: // space looks closer
            guard list.indices.contains(model.selection) else { return true }
            let item = list[model.selection]
            let url = item.kind == .file ? item.filePaths.first.map { URL(fileURLWithPath: $0) } : item.imageFile.map { ClipboardModel.folder.appendingPathComponent($0) }
            if let url { hide(); Activities.shared.preview(url) }
            return true
        case 51: // delete
            // Needs ⌘, so a stray Delete while searching never loses a clip.
            guard cmd, list.indices.contains(model.selection) else { return false }
            model.delete(list[model.selection]); return true
        default:
            if cmd, let ch = characters {
                if ch == "z", model.deleted != nil { model.undoDelete(); return true }
                if ch == "p", list.indices.contains(model.selection) { model.togglePin(list[model.selection]); return true }
                if let n = Int(ch), (1...9).contains(n), list.indices.contains(n - 1) { paste(list[n - 1]); return true }
            }
            return false
        }
    }

    func copyOnly(_ item: ClipItem) {
        ClipboardModel.shared.copy(item)
        haptic()
        withAnimation(Motion.snappy) { ClipboardModel.shared.toast = "Copied"; ClipboardModel.shared.copied = item.id }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { ClipboardController.shared.hide() }
    }

    /// Copies the clip, hands focus back to the app you came from and presses ⌘V
    /// for you (needs Accessibility permission; otherwise it just copies).
    func paste(_ item: ClipItem) {
        ClipboardModel.shared.copy(item)
        haptic()
        let target = previousApp
        hide()
        if intoNote { NoteWindow.shared.pasteClip(); return }
        guard AXIsProcessTrusted() else {
            LiveCenter.shared.post(title: "Copied", detail: "Press ⌘V to paste. Allow Accessibility in Settings to paste automatically.", kind: "clipboard", notify: false)
            return
        }
        target?.activate()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { MainActor.assumeIsolated { Self.pressPaste() } }
    }

    private static func pressPaste() {
        let src = CGEventSource(stateID: .combinedSessionState)
        let down = CGEvent(keyboardEventSource: src, virtualKey: 9, keyDown: true)
        let up = CGEvent(keyboardEventSource: src, virtualKey: 9, keyDown: false)
        down?.flags = .maskCommand; up?.flags = .maskCommand
        down?.post(tap: .cghidEventTap); up?.post(tap: .cghidEventTap)
    }
}
