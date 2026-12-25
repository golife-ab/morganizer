import AppKit
import Combine
import SwiftUI

public final class IslandController {
    public let viewModel: IslandViewModel
    private let registry: ModuleRegistry
    private let onOpenSettings: () -> Void
    private var panel: IslandPanel?
    private var cancellables = Set<AnyCancellable>()
    private var globalMouseMonitor: Any?
    private var localKeyMonitor: Any?
    private var collapseResizeWorkItem: DispatchWorkItem?

    public init(
        registry: ModuleRegistry,
        viewModel: IslandViewModel,
        onOpenSettings: @escaping () -> Void = {}
    ) {
        self.registry = registry
        self.viewModel = viewModel
        self.onOpenSettings = onOpenSettings
    }

    deinit {
        stop()
    }

    public func show() {
        viewModel.resetForLaunch()
        if panel == nil {
            panel = IslandPanel(contentRect: .zero)
            let root = IslandHostView(
                viewModel: viewModel,
                registry: registry,
                onOpenSettings: onOpenSettings
            )
            panel?.contentView = NSHostingView(rootView: root)
        }
        applyPanelFrame(expanded: false, animated: false)
        panel?.orderFrontRegardless()
        installMonitors()

        viewModel.$expanded
            .removeDuplicates()
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] expanded in
                self?.handleExpansionChange(expanded)
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.applyPanelFrame(expanded: self.viewModel.expanded, animated: false)
            }
            .store(in: &cancellables)
    }

    public func stop() {
        collapseResizeWorkItem?.cancel()
        collapseResizeWorkItem = nil
        viewModel.stop()
        if let globalMouseMonitor {
            NSEvent.removeMonitor(globalMouseMonitor)
            self.globalMouseMonitor = nil
        }
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
            self.localKeyMonitor = nil
        }
        cancellables.removeAll()
    }

    public func toggleExpanded() {
        viewModel.toggleExpanded()
    }

    private func handleExpansionChange(_ expanded: Bool) {
        collapseResizeWorkItem?.cancel()
        collapseResizeWorkItem = nil
        if expanded {
            applyPanelFrame(expanded: true, animated: false)
        } else {
            let work = DispatchWorkItem { [weak self] in
                self?.applyPanelFrame(expanded: false, animated: false)
            }
            collapseResizeWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + MorganizerTheme.panelCollapseDelay, execute: work)
        }
    }

    private func screenGeometry() -> NotchLayout.ScreenGeometry {
        guard let screen = NSScreen.main ?? panel?.screen else {
            return NotchLayout.ScreenGeometry(frame: CGRect(x: 0, y: 0, width: 1920, height: 1080))
        }
        return NotchLayout.ScreenGeometry(screen: screen)
    }

    private func panelSize(expanded: Bool) -> NSSize {
        let geometry = screenGeometry()
        if expanded {
            return NotchLayout.expandedPanelSize(for: geometry)
        }
        return NotchLayout.compactPanelSize(for: geometry)
    }

    private func applyPanelFrame(expanded: Bool, animated: Bool) {
        guard let panel else { return }
        let size = panelSize(expanded: expanded)
        let target = NotchLayout.frame(for: size, expanded: expanded, screen: screenGeometry())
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

    private func installMonitors() {
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) {
            [weak self] event in
            self?.handleGlobalMouseDown(event)
        }
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            if self.viewModel.expanded, event.keyCode == 53 {
                self.viewModel.collapse()
                return nil
            }
            return event
        }
    }

    private func handleGlobalMouseDown(_ event: NSEvent) {
        guard viewModel.expanded, let panel else { return }
        _ = event
        let screenPoint = NSEvent.mouseLocation
        if !panel.frame.contains(screenPoint) {
            viewModel.pointerDownOutside()
        }
    }
}

private struct IslandHostView: View {
    @ObservedObject var viewModel: IslandViewModel
    @ObservedObject var registry: ModuleRegistry
    let onOpenSettings: () -> Void

    var body: some View {
        IslandRootView(
            viewModel: viewModel,
            registry: registry,
            screenGeometry: currentScreenGeometry,
            onOpenSettings: onOpenSettings
        )
    }

    private var currentScreenGeometry: NotchLayout.ScreenGeometry {
        if let screen = NSScreen.main {
            return NotchLayout.ScreenGeometry(screen: screen)
        }
        return NotchLayout.ScreenGeometry(frame: CGRect(x: 0, y: 0, width: 1920, height: 1080))
    }
}