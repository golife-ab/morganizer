import Combine
import Foundation

/// Shared reactive state for Island expand/collapse (hotkey, menu bar, hover, click).
public final class IslandViewModel: ObservableObject {
    @Published public private(set) var expanded = false
    @Published public private(set) var pinnedOpen = false

    public init() {}

    public func resetForLaunch() {
        expanded = false
        pinnedOpen = false
    }

    public func toggleExpanded() {
        if expanded {
            collapse()
        } else {
            expanded = true
            pinnedOpen = true
        }
    }

    public func hoverEntered() {
        if !expanded {
            expanded = true
        }
    }

    public func hoverExited() {
        if !pinnedOpen {
            expanded = false
        }
    }

    public func togglePinned() {
        if expanded, pinnedOpen {
            collapse()
        } else {
            expanded = true
            pinnedOpen = true
        }
    }

    public func collapse() {
        expanded = false
        pinnedOpen = false
    }
}