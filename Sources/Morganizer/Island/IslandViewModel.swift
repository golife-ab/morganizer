import Combine
import Foundation

/// Shared reactive state for Island expand/collapse (hotkey, menu bar, hover, click).
public final class IslandViewModel: ObservableObject {
    @Published public private(set) var expanded = false
    @Published public private(set) var pinnedOpen = false
    @Published public private(set) var compactLiveActivity = false
    @Published public private(set) var compactLiveModuleID: String?

    public var onWillExpand: (() -> Void)?

    private var hoverEnterWorkItem: DispatchWorkItem?
    private var hoverExitWorkItem: DispatchWorkItem?

    public init() {}

    deinit {
        cancelHoverTimers()
    }

    public func resetForLaunch() {
        cancelHoverTimers()
        expanded = false
        pinnedOpen = false
    }

    public func stop() {
        cancelHoverTimers()
    }

    public func setCompactLiveActivity(_ active: Bool, moduleID: String?) {
        compactLiveActivity = active
        compactLiveModuleID = active ? moduleID : nil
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

    func openSettings(present: () -> Void) {
        collapse()
        present()
    }

    public func collapse() {
        cancelHoverTimers()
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
