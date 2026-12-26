import AppKit
import Combine
import SwiftUI

public final class IslandController {
    public let viewModel: IslandViewModel
    private let registry: ModuleRegistry
    private let settings: SettingsStore
    private let onOpenSettings: () -> Void
    private var panel: IslandPanel?
    private var cancellables = Set<AnyCancellable>()
    private var moduleSubscriptions = Set<AnyCancellable>()
    private var globalMouseMonitor: Any?
    private var localKeyMonitor: Any?
    private var globalPointerMonitor: Any?
    private var localPointerMonitor: Any?
    private var collapseResizeWorkItem: DispatchWorkItem?
    private var compactResizeWorkItem: DispatchWorkItem?
    private var hostedScreenFrame: CGRect?
    private var fileDragSessionActive = false

    public init(
        registry: ModuleRegistry,
        viewModel: IslandViewModel,
        settings: SettingsStore = .shared,
        onOpenSettings: @escaping () -> Void = {}
    ) {
        self.registry = registry
        self.viewModel = viewModel
        self.settings = settings
        self.onOpenSettings = onOpenSettings
    }

    deinit {
        stop()
    }

    public func show() {
        viewModel.resetForLaunch()
        viewModel.onWillExpand = { [weak self] in
            guard let self else { return }
            self.cancelPendingResize()
            self.applyPanelFrame(expanded: true)
            // Center the compact island in the enlarged window before animating it.
            self.panel?.contentView?.layoutSubtreeIfNeeded()
        }
        if panel == nil {
            panel = IslandPanel(contentRect: .zero)
            let root = IslandHostView(
                viewModel: viewModel,
                registry: registry,
                settings: settings,
                onOpenSettings: onOpenSettings
            )
            let host = IslandHostingView(rootView: root)
            host.sizingOptions = []
            host.wantsLayer = true
            host.layer?.backgroundColor = NSColor.clear.cgColor
            host.layer?.isOpaque = false
            host.layer?.masksToBounds = false
            host.onFileDragEntered = { [weak self] in
                self?.viewModel.fileDragEntered()
            }
            host.onFileDragUpdated = { [weak self] in
                self?.viewModel.fileDragUpdated()
            }
            host.onFileDragExited = { [weak self] in
                self?.viewModel.fileDragExited()
            }
            host.onFileDragDropped = { [weak self] urls in
                self?.acceptDroppedFiles(urls) ?? false
            }
            panel?.contentView = host
            panel?.prepareTransparentChrome()
        }
        bindModuleActivity()
        applyPanelFrame(expanded: false)
        panel?.orderFrontRegardless()
        installMonitors()

        viewModel.$expanded
            .removeDuplicates()
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] expanded in
                guard !expanded, let self, !self.viewModel.expanded else { return }
                self.scheduleCollapseResize()
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.applyPanelFrame(expanded: self.viewModel.expanded)
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.applyPanelFrame(expanded: self.viewModel.expanded)
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.applyPanelFrame(expanded: self.viewModel.expanded)
            }
            .store(in: &cancellables)

        settings.$islandStyle
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.cancelPendingResize()
                self.applyPanelFrame(expanded: self.viewModel.expanded)
            }
            .store(in: &cancellables)
    }

    public func stop() {
        cancelPendingResize()
        viewModel.onWillExpand = nil
        viewModel.stop()
        if let globalMouseMonitor {
            NSEvent.removeMonitor(globalMouseMonitor)
            self.globalMouseMonitor = nil
        }
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
            self.localKeyMonitor = nil
        }
        if let globalPointerMonitor {
            NSEvent.removeMonitor(globalPointerMonitor)
            self.globalPointerMonitor = nil
        }
        if let localPointerMonitor {
            NSEvent.removeMonitor(localPointerMonitor)
            self.localPointerMonitor = nil
        }
        fileDragSessionActive = false
        cancellables.removeAll()
        moduleSubscriptions.removeAll()
    }

    public func toggleExpanded() {
        viewModel.toggleExpanded()
    }

    static func liveCompactModule(in modules: [any MorganizerModule]) -> (any MorganizerModule)? {
        modules
            .filter(\.showsCompactLiveActivity)
            .max(by: { $0.compactLiveActivityRank < $1.compactLiveActivityRank })
    }

    private func bindModuleActivity() {
        registry.$modules
            .receive(on: RunLoop.main)
            .sink { [weak self] modules in
                self?.resubscribeModules(modules)
            }
            .store(in: &cancellables)
        registry.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.refreshCompactLiveActivity()
            }
            .store(in: &cancellables)
    }

    private func resubscribeModules(_ modules: [any MorganizerModule]) {
        moduleSubscriptions.removeAll()
        for module in modules {
            module.changePublisher
                .receive(on: RunLoop.main)
                .sink { [weak self] _ in
                    self?.refreshCompactLiveActivity()
                }
                .store(in: &moduleSubscriptions)
        }
        refreshCompactLiveActivity()
    }

    private func refreshCompactLiveActivity() {
        let live = Self.liveCompactModule(in: registry.enabledModules())
        let active = live != nil
        let changed = viewModel.compactLiveActivity != active
            || viewModel.compactLiveModuleID != live?.id
        viewModel.setCompactLiveActivity(active, moduleID: live?.id)
        guard changed, !viewModel.expanded, collapseResizeWorkItem == nil else { return }

        compactResizeWorkItem?.cancel()
        compactResizeWorkItem = nil
        if active {
            applyPanelFrame(expanded: false)
        } else {
            let work = DispatchWorkItem { [weak self] in
                self?.applyPanelFrame(expanded: false)
            }
            compactResizeWorkItem = work
            DispatchQueue.main.asyncAfter(
                deadline: .now() + MorganizerTheme.panelCollapseDelay,
                execute: work
            )
        }
    }

    private func cancelPendingResize() {
        collapseResizeWorkItem?.cancel()
        collapseResizeWorkItem = nil
        compactResizeWorkItem?.cancel()
        compactResizeWorkItem = nil
    }

    private func scheduleCollapseResize() {
        cancelPendingResize()
        let work = DispatchWorkItem { [weak self] in
            self?.collapseResizeWorkItem = nil
            self?.applyPanelFrame(expanded: false)
        }
        collapseResizeWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + MorganizerTheme.panelCollapseDelay, execute: work)
    }

    private func islandScreen() -> NSScreen? {
        let nsScreens = NSScreen.screens
        let screens = IslandDisplay.screens(from: nsScreens)
        let current = hostedScreenFrame.flatMap { frame in
            screens.firstIndex { $0.frame == frame }
        }
        let query = IslandDisplay.HostQuery(
            pointer: NSEvent.mouseLocation,
            currentHostIndex: current,
            expanded: viewModel.expanded || collapseResizeWorkItem != nil,
            fileDragInProgress: fileDragSessionActive || viewModel.fileDragActive
        )
        if let index = IslandDisplay.hostScreenIndex(in: screens, query: query),
           nsScreens.indices.contains(index) {
            hostedScreenFrame = nsScreens[index].frame
            return nsScreens[index]
        }
        return panel?.screen ?? NSScreen.main ?? nsScreens.first
    }

    private func screenGeometry() -> NotchLayout.ScreenGeometry {
        guard let screen = islandScreen() else {
            return NotchLayout.ScreenGeometry(frame: CGRect(x: 0, y: 0, width: 1920, height: 1080))
        }
        return NotchLayout.ScreenGeometry(screen: screen)
    }

    private func acceptDroppedFiles(_ urls: [URL]) -> Bool {
        let fileURLs = urls.filter(\.isFileURL)
        guard !fileURLs.isEmpty else { return false }
        let providers = fileURLs.map { NSItemProvider(object: $0 as NSURL) }
        let accepted = registry.enabledModules().contains { $0.acceptCompactDrop(providers: providers) }
        if accepted {
            viewModel.fileDragDropped()
        }
        return accepted
    }

    private func applyPanelFrame(expanded: Bool) {
        guard let panel else { return }
        let geometry = screenGeometry()
        if viewModel.screenGeometry != geometry {
            viewModel.screenGeometry = geometry
        }
        let chrome = NotchLayout.chromeStyle(setting: settings.islandStyle, screen: geometry)
        let size: NSSize
        if expanded {
            size = NotchLayout.expandedPanelSize(for: geometry, chrome: chrome)
        } else {
            size = NotchLayout.compactPanelSize(
                for: geometry,
                liveActivity: viewModel.compactLiveActivity,
                chrome: chrome
            )
        }
        let target = NotchLayout.frame(for: size, expanded: expanded, screen: geometry, chrome: chrome)
        panel.applyChromeMask(
            chrome: chrome,
            expanded: expanded,
            liveActivity: viewModel.compactLiveActivity,
            screen: geometry
        )
        panel.setIslandFrame(target)
        panel.applyChromeMask(
            chrome: chrome,
            expanded: expanded,
            liveActivity: viewModel.compactLiveActivity,
            screen: geometry
        )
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
            if self.viewModel.expanded,
               event.keyCode == IslandTabSelection.leftArrowKeyCode
                || event.keyCode == IslandTabSelection.rightArrowKeyCode {
                if self.islandHasTextInputFocus() {
                    return event
                }
                let offset = event.keyCode == IslandTabSelection.leftArrowKeyCode ? -1 : 1
                self.selectAdjacentIslandModule(offset: offset)
                return nil
            }
            return event
        }

        let pointerEvents: NSEvent.EventTypeMask = [
            .mouseMoved,
            .leftMouseDragged,
            .leftMouseUp,
            .leftMouseDown
        ]
        globalPointerMonitor = NSEvent.addGlobalMonitorForEvents(matching: pointerEvents) { [weak self] event in
            self?.handlePointerEvent(event)
        }
        localPointerMonitor = NSEvent.addLocalMonitorForEvents(matching: pointerEvents) { [weak self] event in
            self?.handlePointerEvent(event)
            return event
        }
    }

    private func handlePointerEvent(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDragged:
            if dragPasteboardHasFiles() {
                fileDragSessionActive = true
            }
        case .leftMouseUp:
            fileDragSessionActive = false
        default:
            break
        }

        refreshHostedDisplay()
        if event.type == .leftMouseDown {
            // A click can activate a display and restore its menu bar, which
            // changes collapsed Notch height on a non-notch host.
            applyPanelFrame(expanded: viewModel.expanded)
        }
        syncFileDragWithPointer()
    }

    private func refreshHostedDisplay() {
        let previous = hostedScreenFrame
        _ = islandScreen()
        if hostedScreenFrame != previous {
            applyPanelFrame(expanded: viewModel.expanded)
        }
    }

    /// Relocate the island under a file drag at the top center, then expand to the Shelf.
    private func syncFileDragWithPointer() {
        guard fileDragSessionActive, let panel else { return }
        let point = NSEvent.mouseLocation
        let screenFrame = islandScreen()?.frame ?? .zero
        let overIsland = panel.frame.contains(point)
        let overTopCenter = IslandDisplay.isTopCenter(point, of: screenFrame)
        if overIsland || overTopCenter {
            if viewModel.fileDragActive {
                viewModel.fileDragUpdated()
            } else {
                viewModel.fileDragEntered()
            }
            return
        }
        if viewModel.fileDragActive {
            viewModel.fileDragExited()
        }
    }

    private func dragPasteboardHasFiles() -> Bool {
        NSPasteboard(name: .drag).canReadObject(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        )
    }

    private func handleGlobalMouseDown(_ event: NSEvent) {
        guard viewModel.expanded, let panel else { return }
        _ = event
        let screenPoint = NSEvent.mouseLocation
        if !panel.frame.contains(screenPoint) {
            viewModel.pointerDownOutside()
        }
    }

    private func selectAdjacentIslandModule(offset: Int) {
        viewModel.selectedModuleID = IslandTabSelection.adjacent(
            current: viewModel.selectedModuleID,
            visibleIDs: registry.islandModules().map(\.id),
            offset: offset
        )
    }

    private func islandHasTextInputFocus() -> Bool {
        guard let responder = panel?.firstResponder else { return false }
        if responder is NSTextView { return true }
        if let field = responder as? NSTextField, field.currentEditor() != nil {
            return true
        }
        return false
    }
}

private struct IslandHostView: View {
    @ObservedObject var viewModel: IslandViewModel
    @ObservedObject var registry: ModuleRegistry
    @ObservedObject var settings: SettingsStore
    let onOpenSettings: () -> Void

    var body: some View {
        IslandRootView(
            viewModel: viewModel,
            registry: registry,
            screenGeometry: viewModel.screenGeometry,
            islandStyle: settings.islandStyle,
            onOpenSettings: onOpenSettings
        )
    }
}
