import AppKit
import Combine
import Foundation

/// Shared reactive state for Island expand/collapse (hotkey, menu bar, hover, click, file drag).
public final class IslandViewModel: ObservableObject {
    public static let shelfModuleID = "shelf"

    @Published public private(set) var expanded = false
    @Published public private(set) var pinnedOpen = false
    @Published public private(set) var compactLiveActivity = false
    @Published public private(set) var compactLiveModuleID: String?
    @Published public var selectedModuleID: String?
    @Published public private(set) var fileDragActive = false
    @Published public var screenGeometry = NotchLayout.ScreenGeometry(
        frame: CGRect(x: 0, y: 0, width: 1920, height: 1080)
    )

    public var onWillExpand: (() -> Void)?

    private var hoverEnterWorkItem: DispatchWorkItem?
    private var hoverExitWorkItem: DispatchWorkItem?
    private var keepExpandedAfterDrop = false

    public init() {}

    deinit {
        cancelHoverTimers()
    }

    public func resetForLaunch() {
        cancelHoverTimers()
        expanded = false
        pinnedOpen = false
        fileDragActive = false
        keepExpandedAfterDrop = false
    }

    public func stop() {
        cancelHoverTimers()
        fileDragActive = false
        keepExpandedAfterDrop = false
    }

    public func setCompactLiveActivity(_ active: Bool, moduleID: String?) {
        let resolvedID = active ? moduleID : nil
        guard compactLiveActivity != active || compactLiveModuleID != resolvedID else { return }
        compactLiveActivity = active
        compactLiveModuleID = resolvedID
    }

    public func toggleExpanded() {
        cancelHoverTimers()
        if expanded {
            collapse()
        } else {
            expand(pinned: true)
        }
    }

    public func hoverEntered() {
        hoverExitWorkItem?.cancel()
        hoverExitWorkItem = nil
        keepExpandedAfterDrop = false
        guard !expanded else { return }

        hoverEnterWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.expanded else { return }
            self.expand(pinned: false)
        }
        hoverEnterWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + MorganizerTheme.hoverEnterDelay, execute: work)
    }

    public func hoverExited() {
        hoverEnterWorkItem?.cancel()
        hoverEnterWorkItem = nil
        guard !fileDragActive else { return }
        guard expanded, !pinnedOpen else { return }

        hoverExitWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.collapse()
        }
        hoverExitWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + MorganizerTheme.hoverExitGrace, execute: work)
    }

    /// Compact chrome tapped — expand and pin.
    public func compactTapped() {
        cancelHoverTimers()
        expand(pinned: true)
    }

    public func togglePinned() {
        compactTapped()
    }

    public func pointerDownOutside() {
        cancelHoverTimers()
        collapse()
    }

    /// File drag entered the notch. Expand immediately and show the Shelf.
    public func fileDragEntered(shelfModuleID: String = IslandViewModel.shelfModuleID) {
        cancelHoverTimers()
        keepExpandedAfterDrop = false
        fileDragActive = true
        selectedModuleID = shelfModuleID
        if !expanded {
            expand(pinned: false)
        }
    }

    public func fileDragUpdated() {
        guard fileDragActive else {
            fileDragEntered()
            return
        }
        hoverExitWorkItem?.cancel()
        hoverExitWorkItem = nil
    }

    /// File drag left without dropping. Collapse after the standard exit delay.
    public func fileDragExited() {
        guard fileDragActive || keepExpandedAfterDrop else { return }
        fileDragActive = false
        if keepExpandedAfterDrop {
            keepExpandedAfterDrop = false
            return
        }
        hoverExited()
    }

    /// Drop completed. Keep the expanded Shelf visible until the pointer leaves.
    public func fileDragDropped() {
        cancelHoverTimers()
        fileDragActive = false
        keepExpandedAfterDrop = true
        selectedModuleID = selectedModuleID ?? Self.shelfModuleID
        if !expanded {
            expand(pinned: false)
        }
    }

    func openSettings(present: () -> Void) {
        collapse()
        present()
    }

    public func collapse() {
        cancelHoverTimers()
        fileDragActive = false
        keepExpandedAfterDrop = false
        expanded = false
        pinnedOpen = false
    }

    private func expand(pinned: Bool) {
        onWillExpand?()
        expanded = true
        pinnedOpen = pinned
    }

    private func cancelHoverTimers() {
        hoverEnterWorkItem?.cancel()
        hoverEnterWorkItem = nil
        hoverExitWorkItem?.cancel()
        hoverExitWorkItem = nil
    }
}
