import Foundation

/// Resolves expanded-Island tab selection against the currently visible module IDs.
public enum IslandTabSelection {
    public static let leftArrowKeyCode: UInt16 = 123
    public static let rightArrowKeyCode: UInt16 = 124

    public static func resolved(current: String?, visibleIDs: [String]) -> String? {
        if let current, visibleIDs.contains(current) {
            return current
        }
        return visibleIDs.first
    }

    public static func adjacent(current: String?, visibleIDs: [String], offset: Int) -> String? {
        guard !visibleIDs.isEmpty else { return nil }
        let selected = resolved(current: current, visibleIDs: visibleIDs)
        guard let selected, let index = visibleIDs.firstIndex(of: selected) else {
            return visibleIDs.first
        }
        let count = visibleIDs.count
        let next = (index + offset % count + count) % count
        return visibleIDs[next]
    }
}
