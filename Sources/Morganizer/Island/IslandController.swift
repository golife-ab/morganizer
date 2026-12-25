import AppKit
import Combine
import SwiftUI

public final class IslandController {
    public let viewModel: IslandViewModel
    private let registry: ModuleRegistry
    private var panel: IslandPanel?
    private var cancellables = Set<AnyCancellable>()

    public init(registry: ModuleRegistry, viewModel: IslandViewModel) {
        self.registry = registry
        self.viewModel = viewModel
    }

    public func show() {
        viewModel.resetForLaunch()
        if panel == nil {
            panel = IslandPanel(contentRect: .zero)
            let root = IslandHostView(viewModel: viewModel, registry: registry)
            panel?.contentView = NSHostingView(rootView: root)
        }
        relayout(animated: false)
        panel?.orderFrontRegardless()

        viewModel.$expanded
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] _ in
                self?.relayout(animated: true)
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in self?.relayout(animated: true) }
            .store(in: &cancellables)
    }

    public func toggleExpanded() {
        viewModel.toggleExpanded()
    }

    private func panelSize(expanded: Bool) -> NSSize {
        if expanded {
            let width = MorganizerTheme.Size.expandedHubWidth + MorganizerTheme.Spacing.lg * 2
            let height = MorganizerTheme.Size.expandedHubHeight
                + MorganizerTheme.Size.iconButton
                + MorganizerTheme.Spacing.md * 3
            return NSSize(width: width, height: height)
        }
        return MorganizerTheme.Size.compactPanelSize
    }

    private func relayout(animated: Bool) {
        guard let panel else { return }
        let isExpanded = viewModel.expanded
        let size = panelSize(expanded: isExpanded)
        let target = NotchLayout.metrics(for: size, expanded: isExpanded)
        if animated {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.38
                context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                panel.animator().setFrame(target, display: true)
            }
        } else {
            panel.setFrame(target, display: true)
        }
    }
}

private struct IslandHostView: View {
    @ObservedObject var viewModel: IslandViewModel
    @ObservedObject var registry: ModuleRegistry

    var body: some View {
        IslandRootView(viewModel: viewModel, registry: registry)
            .padding(MorganizerTheme.Spacing.sm)
    }
}