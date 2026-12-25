import SwiftUI

struct IslandExpandedHub: View {
    @ObservedObject var viewModel: IslandViewModel
    @ObservedObject var registry: ModuleRegistry
    let screenGeometry: NotchLayout.ScreenGeometry
    @Binding var selectedModuleID: String?
    let onOpenSettings: () -> Void
    @Namespace private var tabHighlight
    @State private var hoveredTabID: String?
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        VStack(spacing: MorganizerTheme.Spacing.md) {
            headerBar
            innerSurface
                .frame(maxHeight: .infinity)
        }
        .padding(.top, NotchLayout.compactBodyHeight(for: screenGeometry) + MorganizerTheme.Spacing.sm)
        .padding(.horizontal, MorganizerTheme.Radius.expandedTop + MorganizerTheme.Spacing.lg)
        .padding(.bottom, MorganizerTheme.Spacing.lg)
    }

    private var headerBar: some View {
        HStack(spacing: MorganizerTheme.Spacing.xxs) {
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 2) {
                        ForEach(registry.enabledModules(), id: \.id) { module in
                            moduleTab(module)
                        }
                    }
                }
                .onChange(of: selectedModuleID, initial: true) { _, id in
                    if let id { proxy.scrollTo(id) }
                }
            }
            IconButton(systemImage: "gearshape", accessibilityLabel: "Settings") {
                onOpenSettings()
            }
            IconButton(systemImage: "chevron.up", accessibilityLabel: "Collapse") {
                viewModel.collapse()
            }
        }
        .frame(height: MorganizerTheme.Size.iconButton)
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
                    .font(.system(size: 11, weight: .medium))
                Text(module.title)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(selected ? Color.white : MorganizerTheme.ColorToken.secondaryText)
            .padding(.horizontal, MorganizerTheme.Spacing.xs)
            .frame(height: MorganizerTheme.Size.iconButton)
            .contentShape(Capsule())
            .background {
                if selected {
                    Capsule(style: .continuous)
                        .fill(MorganizerTheme.ColorToken.tabSelected)
                        .overlay {
                            Capsule().strokeBorder(MorganizerTheme.specularBorder, lineWidth: 1 / displayScale)
                        }
                        .matchedGeometryEffect(id: "active-tab", in: tabHighlight)
                } else {
                    Capsule().fill(MorganizerTheme.ColorToken.hoverFill)
                        .opacity(hovering ? 1 : 0)
                        .animation(.easeOut(duration: 0.15), value: hovering)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(module.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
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
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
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
