import SwiftUI
import UniformTypeIdentifiers

struct IslandRootView: View {
    @ObservedObject var viewModel: IslandViewModel
    @ObservedObject var registry: ModuleRegistry
    let screenGeometry: NotchLayout.ScreenGeometry
    let onOpenSettings: () -> Void
    @State private var selectedModuleID: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var seamlessIdle: Bool {
        screenGeometry.isNotchedDisplay && !viewModel.expanded && !viewModel.compactLiveActivity
    }

    private var expandedSize: CGSize {
        NotchLayout.expandedPanelSize(for: screenGeometry)
    }

    private var compactSize: CGSize {
        NotchLayout.compactVisualSize(
            for: screenGeometry,
            liveActivity: viewModel.compactLiveActivity
        )
    }

    private var expansionAnimation: Animation {
        viewModel.expanded ? MorganizerTheme.openSpring : MorganizerTheme.closeSpring
    }

    var body: some View {
        let size = viewModel.expanded ? expandedSize : compactSize
        Color.clear.overlay(alignment: .top) {
            NotchChrome(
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
                            selectedModuleID: $selectedModuleID,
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
        .onChange(of: enabledModuleIDs) { _, _ in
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

    private var enabledModuleIDs: [String] {
        registry.enabledModules().map(\.id)
    }

    private var compactDropTargeted: Binding<Bool> {
        Binding(
            get: { viewModel.compactLiveActivity && liveModule?.id != nil && shelfDropActive },
            set: { targeted in
                registry.enabledModules().forEach { $0.setCompactDropTargeted(targeted) }
            }
        )
    }

    private var shelfDropActive: Bool {
        registry.enabledModules().contains { $0.showsCompactLiveActivity && $0.compactLiveActivityRank >= 50 }
    }

    private var compactIsland: some View {
        Group {
            if screenGeometry.isNotchedDisplay {
                notchedCompact
            } else {
                plainCompact
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { viewModel.compactTapped() }
    }

    private var notchedCompact: some View {
        let bodyHeight = NotchLayout.compactBodyHeight(for: screenGeometry)
        return HStack(spacing: 0) {
            if viewModel.compactLiveActivity {
                liveWing(alignment: .center) {
                    Image(systemName: liveModule?.systemImage ?? "circle.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(MorganizerTheme.ColorToken.accent)
                }
            }
            Color.clear
                .frame(width: screenGeometry.notchWidth)
            if viewModel.compactLiveActivity {
                liveWing(alignment: .center) {
                    liveModule?.compactContentErased()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
        }
        .frame(height: bodyHeight, alignment: .center)
    }

    private func liveWing<Content: View>(
        alignment: Alignment,
        @ViewBuilder content: () -> Content
    ) -> some View {
        content()
            .frame(width: NotchLayout.liveWingWidth, height: NotchLayout.compactBodyHeight(for: screenGeometry), alignment: alignment)
            .clipped()
    }

    private var plainCompact: some View {
        HStack(spacing: MorganizerTheme.Spacing.sm) {
            leadingModuleIcon
            if let module = liveModule ?? activeModule {
                module.compactContentErased()
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text("Morganizer")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
            }
        }
        .padding(.horizontal, MorganizerTheme.Spacing.md + MorganizerTheme.Radius.compactTop)
        .frame(height: NotchLayout.compactBodyHeight(for: screenGeometry))
    }

    private var leadingModuleIcon: some View {
        Image(systemName: (liveModule ?? activeModule)?.systemImage ?? "square.grid.2x2")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(MorganizerTheme.ColorToken.accent)
    }

    private var liveModule: (any MorganizerModule)? {
        if let id = viewModel.compactLiveModuleID {
            return registry.enabledModules().first(where: { $0.id == id })
        }
        return IslandController.liveCompactModule(in: registry.enabledModules())
    }

    private var activeModule: (any MorganizerModule)? {
        if let selectedModuleID,
           let module = registry.enabledModules().first(where: { $0.id == selectedModuleID }) {
            return module
        }
        return registry.enabledModules().first
    }

    private func handleCompactDrop(_ providers: [NSItemProvider]) -> Bool {
        let accepted = registry.enabledModules().contains { $0.acceptCompactDrop(providers: providers) }
        if accepted {
            if let live = IslandController.liveCompactModule(in: registry.enabledModules()) {
                selectedModuleID = live.id
            }
            viewModel.compactTapped()
        }
        return accepted
    }

    private func syncSelection() {
        let enabled = registry.enabledModules()
        if let selectedModuleID, enabled.contains(where: { $0.id == selectedModuleID }) {
            return
        }
        selectedModuleID = enabled.first?.id
    }
}
