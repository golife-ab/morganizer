import SwiftUI

struct IslandExpandedHub: View {
    @ObservedObject var viewModel: IslandViewModel
    @ObservedObject var registry: ModuleRegistry
    let screenGeometry: NotchLayout.ScreenGeometry
    @Binding var selectedModuleID: String?
    let onOpenSettings: () -> Void
    @Namespace private var tabHighlight
    @State private var hoveredTabID: String?

    var body: some View {
        VStack(spacing: MorganizerTheme.Spacing.sm) {
            Color.clear
                .frame(height: NotchLayout.compactBodyHeight(for: screenGeometry))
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
            if #available(macOS 26.0, *) {
                GlassEffectContainer(spacing: MorganizerTheme.Spacing.xs) {
                    tabRow(modules)
                }
            } else {
                tabRow(modules)
            }
            IconButton(systemImage: "gearshape", accessibilityLabel: "Settings") {
                onOpenSettings()
            }
            IconButton(systemImage: "chevron.up", accessibilityLabel: "Collapse") {
                viewModel.collapse()
            }
        }
    }

    private func tabRow(_ modules: [any MorganizerModule]) -> some View {
        HStack(spacing: MorganizerTheme.Spacing.xxs) {
            ForEach(modules, id: \.id) { module in
                moduleTab(module)
            }
        }
    }

    private func moduleTab(_ module: any MorganizerModule) -> some View {
        let selected = selectedModuleID == module.id
        let hovering = hoveredTabID == module.id
        return Button {
            withAnimation(MorganizerTheme.openSpring) {
                selectedModuleID = module.id
            }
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
            .background {
                if selected {
                    Capsule(style: .continuous)
                        .fill(Color.clear)
                        .morganizerGlass(
                            in: Capsule(style: .continuous),
                            tint: MorganizerTheme.ColorToken.accent.opacity(0.28),
                            interactive: true
                        )
                        .matchedGeometryEffect(id: "active-tab", in: tabHighlight)
                } else if hovering {
                    Capsule(style: .continuous)
                        .fill(MorganizerTheme.ColorToken.hoverFill)
                }
            }
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredTabID = hovering ? module.id : (hoveredTabID == module.id ? nil : hoveredTabID)
        }
    }

    @ViewBuilder
    private var innerSurface: some View {
        let modules = registry.enabledModules()
        Group {
            if modules.isEmpty {
                emptyState
            } else if let module = activeModule {
                module.expandedContentErased()
                    .id(module.id)
                    .transition(.opacity.combined(with: .scale(scale: 0.985, anchor: .top)))
            } else {
                emptyState
            }
        }
        .padding(MorganizerTheme.Spacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .morganizerGlass(
            in: RoundedRectangle(cornerRadius: MorganizerTheme.Radius.innerSurface, style: .continuous)
        )
        .animation(MorganizerTheme.openSpring, value: selectedModuleID)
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
}
