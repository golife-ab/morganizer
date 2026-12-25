import SwiftUI

struct IslandRootView: View {
    @ObservedObject var viewModel: IslandViewModel
    @ObservedObject var registry: ModuleRegistry
    let screenGeometry: NotchLayout.ScreenGeometry
    let onOpenSettings: () -> Void
    @State private var selectedModuleID: String?

    private var chromeHeight: CGFloat {
        if viewModel.expanded {
            return max(screenGeometry.notchHeight, NotchLayout.compactMinBodyHeight)
                + MorganizerTheme.Size.expandedHubHeight
        }
        return NotchLayout.compactBodyHeight(for: screenGeometry)
    }

    private var chromeWidth: CGFloat {
        if viewModel.expanded {
            return MorganizerTheme.Size.expandedHubWidth
        }
        if screenGeometry.isNotchedDisplay {
            return screenGeometry.notchWidth + 2 * NotchLayout.wingWidth
        }
        return NotchLayout.nonNotchCompactWidth
    }

    var body: some View {
        NotchChrome(expanded: viewModel.expanded, screen: screenGeometry) {
            Group {
                if viewModel.expanded {
                    expandedHub
                } else {
                    compactIsland
                }
            }
            .animation(MorganizerTheme.spring, value: viewModel.expanded)
        }
        .frame(width: chromeWidth, height: chromeHeight, alignment: .top)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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
            leftWing(height: bodyHeight)
            Color.clear
                .frame(width: screenGeometry.notchWidth)
            rightWing(height: bodyHeight)
        }
        .frame(height: bodyHeight, alignment: .bottom)
        .padding(.top, max(0, screenGeometry.notchHeight - bodyHeight))
    }

    private var plainCompact: some View {
        HStack(spacing: MorganizerTheme.Spacing.sm) {
            leadingModuleIcon
            if let module = activeModule {
                module.compactContentErased()
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text("Morganizer")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
            }
        }
        .padding(.horizontal, MorganizerTheme.Spacing.md)
        .frame(height: NotchLayout.compactBodyHeight(for: screenGeometry))
    }

    private func leftWing(height: CGFloat) -> some View {
        HStack(spacing: MorganizerTheme.Spacing.xs) {
            leadingModuleIcon
        }
        .frame(width: NotchLayout.wingWidth, height: height, alignment: .center)
    }

    private func rightWing(height: CGFloat) -> some View {
        HStack(spacing: MorganizerTheme.Spacing.xs) {
            if let module = activeModule {
                module.compactContentErased()
                    .lineLimit(1)
            } else {
                Text("Morganizer")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
            }
        }
        .padding(.horizontal, MorganizerTheme.Spacing.sm)
        .frame(width: NotchLayout.wingWidth, height: height, alignment: .center)
    }

    private var leadingModuleIcon: some View {
        Image(systemName: activeModule?.systemImage ?? "square.grid.2x2")
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(MorganizerTheme.ColorToken.accent)
    }

    private var expandedHub: some View {
        VStack(spacing: MorganizerTheme.Spacing.sm) {
            Color.clear
                .frame(height: max(screenGeometry.notchHeight, NotchLayout.compactMinBodyHeight))
            headerBar
            innerSurface
                .frame(maxHeight: .infinity)
        }
        .padding(.horizontal, MorganizerTheme.Spacing.lg)
        .padding(.bottom, MorganizerTheme.Spacing.lg)
    }

    private var headerBar: some View {
        let modules = registry.enabledModules()
        return HStack(spacing: MorganizerTheme.Spacing.xxs) {
            if !modules.isEmpty {
                ForEach(modules, id: \.id) { module in
                    moduleTab(module)
                }
            }
            IconButton(systemImage: "gearshape", accessibilityLabel: "Settings") {
                onOpenSettings()
            }
            IconButton(systemImage: "chevron.up", accessibilityLabel: "Collapse") {
                viewModel.collapse()
            }
        }
    }

    private func moduleTab(_ module: any MorganizerModule) -> some View {
        let selected = selectedModuleID == module.id
        return Button {
            selectedModuleID = module.id
        } label: {
            HStack(spacing: MorganizerTheme.Spacing.xxs) {
                Image(systemName: module.systemImage)
                    .font(.system(size: 11.5, weight: .semibold))
                Text(module.title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(
                Capsule(style: .continuous)
                    .fill(selected ? MorganizerTheme.ColorToken.tabSelected : .clear)
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var innerSurface: some View {
        let modules = registry.enabledModules()
        Group {
            if modules.isEmpty {
                emptyState
            } else if let module = activeModule {
                module.expandedContentErased()
            } else {
                emptyState
            }
        }
        .padding(MorganizerTheme.Spacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: MorganizerTheme.Radius.innerSurface, style: .continuous)
                .fill(MorganizerTheme.ColorToken.islandInnerSurface)
        )
    }

    private var emptyState: some View {
        VStack(spacing: MorganizerTheme.Spacing.md) {
            Image(systemName: "puzzlepiece.extension")
                .font(.system(size: 32))
                .foregroundStyle(MorganizerTheme.ColorToken.accent)
            Text("Welcome to Morganizer")
                .font(.headline)
                .foregroundStyle(.white)
            Text("Enable modules in Settings to populate the island.")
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