import AppKit
import SwiftUI

enum AccessibilityAppDragOperation {
    /// System Settings accepts copy; `.generic` covers destinations that do not advertise copy.
    static let sourceMask: NSDragOperation = [.copy, .generic]
}

enum AccessibilityAppPasteboard {
    static let filenamesType = NSPasteboard.PasteboardType("NSFilenamesPboardType")
    static let fileURLType = NSPasteboard.PasteboardType("public.file-url")

    /// `NSURL` already publishes `public.file-url` and the legacy filenames list.
    /// Declaring `NSFilenamesPboardType` from `NSPasteboardWriting` is rejected as an invalid UTI.
    static func writer(for url: URL) -> NSURL {
        url.standardizedFileURL as NSURL
    }
}

/// AppKit drag source that writes the Morganizer `.app` URL for System Settings.
final class AccessibilityAppDragView: NSView, NSDraggingSource {
    var bundleURL: URL?
    var appIcon: NSImage?
    var dragEnabled = false

    private var mouseDownEvent: NSEvent?
    private var isDragging = false

    override var isFlipped: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override var mouseDownCanMoveWindow: Bool { false }

    override func resetCursorRects() {
        discardCursorRects()
        addCursorRect(bounds, cursor: dragEnabled ? .openHand : .arrow)
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate()
        mouseDownEvent = event
        if dragEnabled {
            NSCursor.closedHand.set()
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard dragEnabled, let bundleURL, let mouseDownEvent else { return }
        let start = convert(mouseDownEvent.locationInWindow, from: nil)
        let current = convert(event.locationInWindow, from: nil)
        let distance = hypot(current.x - start.x, current.y - start.y)
        guard distance >= 3, !isDragging else { return }
        beginAppDrag(bundleURL: bundleURL, event: mouseDownEvent)
    }

    override func mouseUp(with event: NSEvent) {
        mouseDownEvent = nil
        if dragEnabled, !isDragging {
            NSCursor.openHand.set()
        }
    }

    func draggingSession(
        _ session: NSDraggingSession,
        sourceOperationMaskFor context: NSDraggingContext
    ) -> NSDragOperation {
        AccessibilityAppDragOperation.sourceMask
    }

    func draggingSession(_ session: NSDraggingSession, willBeginAt screenPoint: NSPoint) {
        isDragging = true
        NSCursor.closedHand.set()
    }

    func draggingSession(
        _ session: NSDraggingSession,
        endedAt screenPoint: NSPoint,
        operation: NSDragOperation
    ) {
        isDragging = false
        mouseDownEvent = nil
        NSCursor.openHand.set()
        window?.invalidateCursorRects(for: self)
    }

    func configure(bundleURL: URL?, icon: NSImage?, enabled: Bool) {
        self.bundleURL = bundleURL
        self.appIcon = icon
        self.dragEnabled = enabled
        window?.invalidateCursorRects(for: self)
    }

    private func beginAppDrag(bundleURL: URL, event: NSEvent) {
        let writer = AccessibilityAppPasteboard.writer(for: bundleURL)
        let item = NSDraggingItem(pasteboardWriter: writer)
        let icon = appIcon ?? NSWorkspace.shared.icon(forFile: bundleURL.path)
        let side = min(bounds.width, bounds.height, 72)
        let frame = NSRect(
            x: (bounds.width - side) / 2,
            y: (bounds.height - side) / 2,
            width: side,
            height: side
        )
        item.setDraggingFrame(frame, contents: icon)
        beginDraggingSession(with: [item], event: event, source: self)
        mouseDownEvent = nil
    }
}

struct AccessibilityAppDragRepresentable: NSViewRepresentable {
    let bundleURL: URL?
    let icon: NSImage
    let enabled: Bool

    func makeNSView(context: Context) -> AccessibilityAppDragView {
        let view = AccessibilityAppDragView()
        view.configure(bundleURL: bundleURL, icon: icon, enabled: enabled)
        return view
    }

    func updateNSView(_ nsView: AccessibilityAppDragView, context: Context) {
        nsView.configure(bundleURL: bundleURL, icon: icon, enabled: enabled)
    }
}
