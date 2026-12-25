import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Non-activating floating panel aligned to the notch region.
final class IslandPanel: NSPanel {
    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.nonactivatingPanel, .borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        titlebarAppearsTransparent = true
        titleVisibility = .hidden
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        isMovable = false
        isMovableByWindowBackground = false
        registerForDraggedTypes(Self.draggedFileTypes)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    /// Keep the island flush with the top of the display. AppKit otherwise
    /// pushes overlapping windows below the menu bar when a screen is inactive
    /// or when it re-constrains frames after a display change.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }

    static let draggedFileTypes: [NSPasteboard.PasteboardType] = [
        .fileURL,
        NSPasteboard.PasteboardType(UTType.fileURL.identifier)
    ]
}

/// Hosting view that owns AppKit file-drag destination callbacks.
/// Hover tracking is unreliable on a non-key panel during a Finder drag, so
/// expansion is driven from `NSDraggingDestination` instead.
final class IslandHostingView<Content: View>: NSHostingView<Content> {
    var onFileDragEntered: (() -> Void)?
    var onFileDragUpdated: (() -> Void)?
    var onFileDragExited: (() -> Void)?
    var onFileDragDropped: (([URL]) -> Bool)?

    required init(rootView: Content) {
        super.init(rootView: rootView)
        registerForDraggedTypes(IslandPanel.draggedFileTypes)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard containsFileURLs(sender) else {
            return super.draggingEntered(sender)
        }
        onFileDragEntered?()
        _ = super.draggingEntered(sender)
        return .copy
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard containsFileURLs(sender) else {
            return super.draggingUpdated(sender)
        }
        onFileDragUpdated?()
        _ = super.draggingUpdated(sender)
        return .copy
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        onFileDragExited?()
        super.draggingExited(sender)
    }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        containsFileURLs(sender) || super.prepareForDragOperation(sender)
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let urls = fileURLs(from: sender)
        if !urls.isEmpty, onFileDragDropped?(urls) == true {
            return true
        }
        return super.performDragOperation(sender)
    }

    private func containsFileURLs(_ sender: NSDraggingInfo) -> Bool {
        !fileURLs(from: sender).isEmpty
            || sender.draggingPasteboard.canReadObject(
                forClasses: [NSURL.self],
                options: [.urlReadingFileURLsOnly: true]
            )
    }

    private func fileURLs(from sender: NSDraggingInfo) -> [URL] {
        let objects = sender.draggingPasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL]
        return (objects ?? []).filter(\.isFileURL)
    }
}
