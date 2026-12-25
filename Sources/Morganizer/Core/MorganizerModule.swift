import Combine
import Foundation
import SwiftUI

/// Feature modules conform to this contract; Core owns registration and settings keys.
public protocol MorganizerModule: AnyObject, ObservableObject {
    var id: String { get }
    var title: String { get }
    var systemImage: String { get }
    var isEnabled: Bool { get set }
    /// True when the module has hotkeys, overlays, listeners, compact live activity,
    /// or other behavior outside the expanded Island. Settings then separates
    /// Enable from Show in Island.
    var runsOutsideExpandedIsland: Bool { get }

    /// True when compact wings should slide out beside a hardware notch.
    var showsCompactLiveActivity: Bool { get }
    /// Higher ranks win when more than one module is live.
    var compactLiveActivityRank: Int { get }
    /// Type-erased change stream so Island can observe existential modules.
    var changePublisher: AnyPublisher<Void, Never> { get }

    associatedtype CompactBody: View
    associatedtype CompactLiveLeading: View
    associatedtype CompactLiveTrailing: View
    associatedtype ExpandedBody: View
    associatedtype SettingsBody: View

    @ViewBuilder func compactContent() -> CompactBody
    @ViewBuilder func compactLiveLeading() -> CompactLiveLeading
    @ViewBuilder func compactLiveTrailing() -> CompactLiveTrailing
    @ViewBuilder func expandedContent() -> ExpandedBody
    @ViewBuilder func settingsContent() -> SettingsBody

    func start()
    func stop()
    func setCompactDropTargeted(_ targeted: Bool)
    func acceptCompactDrop(providers: [NSItemProvider]) -> Bool
}

public extension MorganizerModule {
    var showsCompactLiveActivity: Bool { false }
    var compactLiveActivityRank: Int { 0 }
    var runsOutsideExpandedIsland: Bool { false }

    var changePublisher: AnyPublisher<Void, Never> {
        objectWillChange
            .map { _ in () }
            .eraseToAnyPublisher()
    }

    @ViewBuilder func settingsContent() -> EmptyView {
        EmptyView()
    }

    @ViewBuilder func compactLiveLeading() -> EmptyView {
        EmptyView()
    }

    @ViewBuilder func compactLiveTrailing() -> some View {
        compactContent()
    }

    func compactContentErased() -> AnyView {
        AnyView(compactContent())
    }

    func compactLiveLeadingErased() -> AnyView {
        AnyView(compactLiveLeading())
    }

    func compactLiveTrailingErased() -> AnyView {
        AnyView(compactLiveTrailing())
    }

    func expandedContentErased() -> AnyView {
        AnyView(expandedContent())
    }

    func settingsContentErased() -> AnyView {
        AnyView(settingsContent())
    }

    func setCompactDropTargeted(_ targeted: Bool) {}

    func acceptCompactDrop(providers: [NSItemProvider]) -> Bool {
        false
    }
}
