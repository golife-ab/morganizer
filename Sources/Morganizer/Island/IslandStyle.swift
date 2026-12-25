import Foundation

/// User preference for compact island chrome.
public enum IslandStyle: String, CaseIterable, Identifiable, Sendable {
    case automatic
    case notch
    case dynamicIsland

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .automatic: return "Automatic"
        case .notch: return "Notch"
        case .dynamicIsland: return "Dynamic Island"
        }
    }

    /// Resolves Automatic from the physical camera notch (`safeAreaInsets.top > 0`).
    public func resolved(hasNotch: Bool) -> IslandChromeStyle {
        switch self {
        case .automatic:
            return hasNotch ? .notch : .dynamicIsland
        case .notch:
            return .notch
        case .dynamicIsland:
            return .dynamicIsland
        }
    }
}

/// Concrete silhouette used for layout, hover, and drawing.
public enum IslandChromeStyle: String, Equatable, Sendable {
    case notch
    case dynamicIsland
}
