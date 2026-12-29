import SwiftUI
import UniformTypeIdentifiers

struct IslandRootView: View {
    @ObservedObject var viewModel: IslandViewModel
    @ObservedObject var registry: ModuleRegistry
    let screenGeometry: NotchLayout.ScreenGeometry
    let islandStyle: IslandStyle
    let onOpenSettings: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var selectedModuleID: Binding<String?> {
        Binding(
            get: { viewModel.selectedModuleID },
            set: { viewModel.selectedModuleID = $0 }
        )
    }

    private var chrome: IslandChromeStyle {
        NotchLayout.chromeStyle(setting: islandStyle, screen: screenGeometry)
    }

    private var seamlessIdle: Bool {
        chrome == .notch
            && screenGeometry.isNotchedDisplay
            && !viewModel.expanded
            && !viewModel.compactLiveActivity
    }

    private var expandedSize: CGSize {
        NotchLayout.expandedPanelSize(for: screenGeometry, chrome: chrome)
    }

    private var compactSize: CGSize {
        NotchLayout.compactVisualSize(
            for: screenGeometry,
            liveActivity: viewModel.compactLiveActivity,
            chrome: chrome
        )
    }

    private var expansionAnimation: Animation {
        viewModel.expanded ? MorganizerTheme.openSpring : MorganizerTheme.closeSpring
    }

    var body: some View {
        let size = viewModel.expanded ? expandedSize : compactSize
        // Top-align in both chrome styles so the compact silhouette stays glued to
        // the panel top when `onWillExpand` grows the window before the spring runs.
        Color.clear.overlay(alignment: .top) {
            IslandChrome(
                chrome: chrome,
                expanded: viewModel.expanded,
                liveActivity: viewModel.compactLiveActivity,
                seamlessIdle: seamlessIdle
            ) {
                Group {
                    if viewModel.expanded {
                        IslandExpandedHub(
                            viewModel: viewModel,
                            registry: registry,
                            screenGeometry: screenGeometry,
                            chrome: chrome,
                            selectedModuleID: selectedModuleID,
                            onOpenSettings: onOpenSettings
                        )
                        .frame(width: expandedSize.width, height: expandedSize.height, alignment: .top)
                        .transition(hubTransition)
                    } else {
                        compactIsland
                            .frame(width: compactSize.width, height: compactSize.height)
                            .transition(.asymmetric(
                                insertion: .opacity.animation(.easeOut(duration: 0.12).delay(0.10)),
                                removal: .opacity.animation(.easeOut(duration: 0.08))
                            ))
                    }
                }
            }
            .frame(width: size.width, height: size.height, alignment: .top)
            .animation(reduceMotion ? nil : expansionAnimation, value: viewModel.expanded)
            .animation(reduceMotion ? nil : MorganizerTheme.liveSpring, value: viewModel.compactLiveActivity)
            .animation(reduceMotion ? nil : MorganizerTheme.liveSpring, value: chrome)
        }
        .contentShape(Rectangle())
        .preferredColorScheme(.dark)
        .onHover { hovering in
            if hovering {
                viewModel.hoverEntered()
            } else {
                viewModel.hoverExited()
            }
        }
        .onDrop(of: [UTType.fileURL], isTargeted: compactDropTargeted) { providers in
            handleCompactDrop(providers)
        }
        .onChange(of: registry.modules.count) { _, _ in
            syncSelection()
        }
        .onChange(of: islandModuleIDs) { _, _ in
            syncSelection()
        }
        .onChange(of: viewModel.selectedModuleID) { _, _ in
            syncSelection()
        }
        .onAppear { syncSelection() }
    }

    private var hubTransition: AnyTransition {
        if reduceMotion { return .opacity }
        return .asymmetric(
            insertion: .opacity.combined(with: .scale(scale: 0.97, anchor: .top))
                .animation(.easeOut(duration: 0.16).delay(0.11)),
            removal: .opacity.combined(with: .scale(scale: 0.98, anchor: .top))
                .animation(.easeOut(duration: 0.08))
        )
    }

    private var islandModuleIDs: [String] {
        registry.islandModules().map(\.id)
    }

    private var compactDropTargeted: Binding<Bool> {
        Binding(
            get: { viewModel.fileDragActive },
            set: { targeted in
                registry.enabledModules().forEach { $0.setCompactDropTargeted(targeted) }
                // SwiftUI can mark the compact island targeted during a click.
                // Only a genuine file-drag session may open the Shelf from this path.
                if targeted, viewModel.fileDragSessionActive || viewModel.fileDragActive {
                    viewModel.fileDragEntered()
                }
                // Do not collapse when SwiftUI clears isTargeted. Expanding swaps
                // the compact view for the Shelf, which can clear the compact
                // target while the file drag is still inside the island.
                // NSDraggingDestination draggingExited handles a real exit.
            }
        )
    }

    private var compactIsland: some View {
        Group {
            if viewModel.compactLiveActivity {
                liveCompact
            } else if chrome == .notch && screenGeometry.isNotchedDisplay {
                Color.clear
            } else if chrome == .dynamicIsland {
                Color.clear
            } else {
                idleNotchFallback
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { viewModel.compactTapped() }
    }

    /// Media artwork on the collapsed island opens the Media tab while playback is live.
    private var compactMediaTapModuleID: String? {
        guard viewModel.compactLiveActivity,
              viewModel.compactLiveModuleID == IslandViewModel.mediaModuleID,
              islandModuleIDs.contains(IslandViewModel.mediaModuleID) else {
            return nil
        }
        return IslandViewModel.mediaModuleID
    }

    private var liveCompact: some View {
        Group {
            if chrome == .notch {
                notchedLiveCompact
            } else {
                capsuleLiveCompact
            }
        }
    }

    private var notchedLiveCompact: some View {
        let bodyHeight = NotchLayout.collapsedCompactHeight(
            for: screenGeometry,
            liveActivity: true,
            chrome: chrome
        )
        let gap = screenGeometry.isNotchedDisplay ? screenGeometry.notchWidth : NotchLayout.notchWidthFallback
        return HStack(spacing: 0) {
            liveWing(alignment: .center, height: bodyHeight) {
                liveLeadingTapTarget
                    .padding(.leading, NotchLayout.liveWingOuterInset)
                    .padding(.trailing, NotchLayout.liveWingInnerInset)
            }
            Color.clear
                .frame(width: gap)
            liveWing(alignment: .center, height: bodyHeight) {
                liveTrailing
                    .padding(.leading, NotchLayout.liveWingInnerInset)
                    .padding(.trailing, NotchLayout.liveWingOuterInset)
            }
        }
        .frame(height: bodyHeight, alignment: .center)
    }

    private var capsuleLiveCompact: some View {
        HStack(spacing: 0) {
            liveLeadingTapTarget
                .frame(maxWidth: .infinity, alignment: .leading)
            liveTrailing
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, 16)
        .frame(height: NotchLayout.collapsedCompactHeight(
            for: screenGeometry,
            liveActivity: true,
            chrome: chrome
        ))
    }

    private var liveLeadingTapTarget: some View {
        liveLeading
            .contentShape(Rectangle())
            .highPriorityGesture(
                TapGesture().onEnded {
                    viewModel.compactTapped(openingModuleID: compactMediaTapModuleID)
                }
            )
    }

    private var liveLeading: some View {
        Group {
            if let module = liveModule {
                module.compactLiveLeadingErased()
            } else {
                Image(systemName: "circle.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(MorganizerTheme.ColorToken.accent)
            }
        }
    }

    private var liveTrailing: some View {
        Group {
            if let module = liveModule {
                module.compactLiveTrailingErased()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
    }

    private func liveWing<Content: View>(
        alignment: Alignment,
        height: CGFloat,
        @ViewBuilder content: () -> Content
    ) -> some View {
        content()
            .frame(width: NotchLayout.liveWingWidth, height: height, alignment: alignment)
            .clipped()
    }

    private var idleNotchFallback: some View {
        Color.clear
            .frame(height: NotchLayout.collapsedIdleHeight(for: screenGeometry, chrome: chrome))
    }

    private var liveModule: (any MorganizerModule)? {
        if let id = viewModel.compactLiveModuleID {
            return registry.enabledModules().first(where: { $0.id == id })
        }
        return IslandController.liveCompactModule(in: registry.enabledModules())
    }

    private func handleCompactDrop(_ providers: [NSItemProvider]) -> Bool {
        let accepted = registry.enabledModules().contains { $0.acceptCompactDrop(providers: providers) }
        if accepted {
            viewModel.fileDragDropped()
            if islandModuleIDs.contains(IslandViewModel.shelfModuleID) {
                viewModel.selectedModuleID = IslandViewModel.shelfModuleID
            } else {
                syncSelection()
            }
        }
        return accepted
    }

    private func syncSelection() {
        let resolved = IslandTabSelection.resolved(
            current: viewModel.selectedModuleID,
            visibleIDs: islandModuleIDs
        )
        if viewModel.selectedModuleID != resolved {
            viewModel.selectedModuleID = resolved
        }
    }
}
