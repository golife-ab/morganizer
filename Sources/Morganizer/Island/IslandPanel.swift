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
        prepareTransparentChrome()
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    /// Keep the island flush with the top of the display. AppKit otherwise
    /// pushes overlapping windows below the menu bar when a screen is inactive
    /// or when it re-constrains frames after a display change.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }

    override func setFrame(_ frameRect: NSRect, display flag: Bool) {
        super.setFrame(frameRect, display: flag)
        prepareTransparentChrome()
        refreshChromeMask()
    }

    override func setFrame(_ frameRect: NSRect, display displayFlag: Bool, animate animateFlag: Bool) {
        super.setFrame(frameRect, display: displayFlag, animate: animateFlag)
        prepareTransparentChrome()
        refreshChromeMask()
    }

    /// Move or resize only when the target differs. Always restore transparency
    /// so a dual-display activation redraw cannot flash an opaque rectangle.
    @discardableResult
    func setIslandFrame(_ frameRect: NSRect) -> Bool {
        prepareTransparentChrome()
        guard IslandPanelFrame.needsUpdate(current: frame, target: frameRect) else {
            refreshChromeMask()
            return false
        }
        setFrame(frameRect, display: true)
        invalidateShadow()
        hasShadow = false
        prepareTransparentChrome()
        refreshChromeMask()
        return true
    }

    func prepareTransparentChrome() {
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        guard let contentView else { return }
        contentView.wantsLayer = true
        contentView.layer?.isOpaque = false
        contentView.layer?.backgroundColor = NSColor.clear.cgColor
        contentView.layer?.masksToBounds = false
    }

    func applyChromeMask(
        chrome: IslandChromeStyle,
        expanded: Bool,
        liveActivity: Bool,
        screen: NotchLayout.ScreenGeometry
    ) {
        maskChrome = chrome
        maskExpanded = expanded
        maskLiveActivity = liveActivity
        maskScreen = screen
        refreshChromeMask()
    }

    private var maskChrome: IslandChromeStyle = .dynamicIsland
    private var maskExpanded = false
    private var maskLiveActivity = false
    private var maskScreen = NotchLayout.ScreenGeometry(
        frame: CGRect(x: 0, y: 0, width: 1920, height: 1080)
    )
    private var chromeMaskLayer: CAShapeLayer?

    func refreshChromeMask() {
        prepareTransparentChrome()
        guard let contentView, let layer = contentView.layer else { return }
        guard IslandChromeMask.usesAppKitMask(for: maskChrome) else {
            layer.mask = nil
            chromeMaskLayer = nil
            return
        }
        let bounds = contentView.bounds
        guard bounds.width > 0, bounds.height > 0 else { return }

        let mask = chromeMaskLayer ?? IslandChromeMask.makeMaskLayer()
        chromeMaskLayer = mask
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        mask.frame = bounds
        let flipped = contentView.isFlipped || layer.isGeometryFlipped
        mask.path = IslandChromeMask.path(
            panelBounds: bounds,
            screen: maskScreen,
            expanded: maskExpanded,
            liveActivity: maskLiveActivity,
            flipped: flipped
        )
        layer.mask = mask
        CATransaction.commit()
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
        wantsLayer = true
        layer?.isOpaque = false
        layer?.backgroundColor = NSColor.clear.cgColor
        layer?.masksToBounds = false
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        wantsLayer = true
        layer?.isOpaque = false
        layer?.backgroundColor = NSColor.clear.cgColor
        (window as? IslandPanel)?.prepareTransparentChrome()
        (window as? IslandPanel)?.refreshChromeMask()
    }

    override func layout() {
        super.layout()
        (window as? IslandPanel)?.prepareTransparentChrome()
        (window as? IslandPanel)?.refreshChromeMask()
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
