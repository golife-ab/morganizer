import SwiftUI

/// Feature modules conform to this contract; Core owns registration and settings keys.
public protocol MorganizerModule: AnyObject, ObservableObject {
    var id: String { get }
    var title: String { get }
    var systemImage: String { get }
    var isEnabled: Bool { get set }

    associatedtype CompactBody: View
    associatedtype ExpandedBody: View
    associatedtype SettingsBody: View

    @ViewBuilder func compactContent() -> CompactBody
    @ViewBuilder func expandedContent() -> ExpandedBody
    @ViewBuilder func settingsContent() -> SettingsBody

    func start()
    func stop()
}

public extension MorganizerModule {
    @ViewBuilder func settingsContent() -> EmptyView {
        EmptyView()
    }

    func compactContentErased() -> AnyView {
        AnyView(compactContent())
    }

    func expandedContentErased() -> AnyView {
        AnyView(expandedContent())
    }

    func settingsContentErased() -> AnyView {
        AnyView(settingsContent())
    }
}