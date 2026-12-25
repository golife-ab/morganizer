import SwiftUI

struct IslandRootView: View {
    @ObservedObject var viewModel: IslandViewModel
    @ObservedObject var registry: ModuleRegistry
    @State private var selectedModuleID: String?

    var body: some View {
        ZStack {
            if viewModel.expanded {
                expandedHub
                    .transition(.scale(scale: 0.92, anchor: .top).combined(with: .opacity))
            } else {
                compactPill
                    .transition(.scale(scale: 0.9, anchor: .top).combined(with: .opacity))
            }
        }
        .animation(MorganizerTheme.spring, value: viewModel.expanded)
        .onHover { hovering in
            if hovering {
                viewModel.hoverEntered()
            } else {
                viewModel.hoverExited()
            }
        }
        .onChange(of: registry.modules.count) { _, _ in
            syncSelection()
        }
        .onChange(of: enabledModuleIDs) { _, _ in
            syncSelection()
        }
        .onAppear { syncSelection() }
    }

    private var enabledModuleIDs: [String] {
        registry.enabledModules().map(\.id)
    }

    private var compactPill: some View {
        PillView {
            HStack(spacing: MorganizerTheme.Spacing.sm) {
                Image(systemName: "sparkles")
                    .foregroundStyle(MorganizerTheme.ColorToken.accent)
                if let module = activeModule {
                    module.compactContentErased()
                } else {
                    Text("Morganizer")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
        }
        .onTapGesture { viewModel.togglePinned() }
    }

    private var expandedHub: some View {
        VStack(spacing: MorganizerTheme.Spacing.sm) {
            tabBar
            CardView {
                hubContent
            }
            .frame(
                width: MorganizerTheme.Size.expandedHubWidth,
                height: MorganizerTheme.Size.expandedHubHeight
            )
        }
    }

    private var tabBar: some View {
        let modules = registry.enabledModules()
        return HStack(spacing: MorganizerTheme.Spacing.xs) {
            if modules.isEmpty {
                EmptyView()
            } else {
                ForEach(modules, id: \.id) { module in
                    IconButton(
                        systemImage: module.systemImage,
                        accessibilityLabel: module.title
                    ) {
                        selectedModuleID = module.id
                    }
                    .background(
                        RoundedRectangle(cornerRadius: MorganizerTheme.Radius.button)
                            .fill(selectedModuleID == module.id ? MorganizerTheme.ColorToken.tabSelected : .clear)
                    )
                }
            }
            Spacer(minLength: 0)
            IconButton(systemImage: "minus.circle", accessibilityLabel: "Collapse") {
                viewModel.collapse()
            }
        }
        .padding(.horizontal, MorganizerTheme.Spacing.sm)
    }

    @ViewBuilder
    private var hubContent: some View {
        let modules = registry.enabledModules()
        if modules.isEmpty {
            emptyState
        } else if let module = activeModule {
            module.expandedContentErased()
        } else {
            emptyState
        }
    }

    private var emptyState: some View {
        VStack(spacing: MorganizerTheme.Spacing.md) {
            Image(systemName: "puzzlepiece.extension")
                .font(.system(size: 32))
                .foregroundStyle(MorganizerTheme.ColorToken.accent)
            Text("Welcome to Morganizer")
                .font(.headline)
                .foregroundStyle(.white)
            Text("Modules you enable will appear here. Phase 3 adds Media, HUD, Clipboard, and more.")
                .font(.subheadline)
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var activeModule: (any MorganizerModule)? {
        if let selectedModuleID,
           let module = registry.enabledModules().first(where: { $0.id == selectedModuleID }) {
            return module
        }
        return registry.enabledModules().first
    }

    private func syncSelection() {
        let enabled = registry.enabledModules()
        if let selectedModuleID, enabled.contains(where: { $0.id == selectedModuleID }) {
            return
        }
        selectedModuleID = enabled.first?.id
    }
}