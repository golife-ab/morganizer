import SwiftUI

struct IslandExpandedHub: View {
    @ObservedObject var viewModel: IslandViewModel
    @ObservedObject var registry: ModuleRegistry
    let screenGeometry: NotchLayout.ScreenGeometry
    let chrome: IslandChromeStyle
    @Binding var selectedModuleID: String?
    let onOpenSettings: () -> Void
    @Namespace private var tabHighlight
    @State private var hoveredTabID: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 12) {
            headerBar
            moduleContent
        }
        .padding(.top, NotchLayout.compactBodyHeight(for: screenGeometry, chrome: chrome) + 8)
        .padding(.horizontal, 34)
        .padding(.bottom, 16)
    }

    private var headerBar: some View {
        HStack(spacing: 8) {
            Text(activeModule?.title ?? "Morganizer")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)
                .contentTransition(.opacity)
            Spacer()
            IconButton(systemImage: "gearshape", accessibilityLabel: "Settings", action: onOpenSettings)
            IconButton(systemImage: "chevron.up", accessibilityLabel: "Collapse") {
                viewModel.collapse()
            }
        }
        .frame(height: 36)
        .overlay {
            if let activeModule {
                HStack(spacing: 2) {
                    ForEach(registry.enabledModules(), id: \.id) { module in
                        moduleTab(module, selected: activeModule.id == module.id)
                    }
                }
                .padding(3)
                .morganizerGlass(in: Capsule())
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.12) : .snappy(duration: 0.28), value: selectedModuleID)
    }

    private func moduleTab(_ module: any MorganizerModule, selected: Bool) -> some View {
        let hovering = hoveredTabID == module.id
        return Button {
            selectedModuleID = module.id
        } label: {
            Image(systemName: module.systemImage)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(selected || hovering ? .white : MorganizerTheme.ColorToken.secondaryText)
                .frame(width: 38, height: 30)
                .contentShape(Rectangle())
                .background {
                    if selected {
                        Capsule()
                            .fill(MorganizerTheme.ColorToken.tabSelected)
                            .overlay(Capsule().strokeBorder(MorganizerTheme.specularBorder, lineWidth: 0.75))
                            .matchedGeometryEffect(id: "selection", in: tabHighlight)
                    } else {
                        Capsule().fill(MorganizerTheme.ColorToken.hoverFill)
                            .opacity(hovering ? 1 : 0)
                            .animation(.easeOut(duration: 0.12), value: hovering)
                    }
                }
        }
        .buttonStyle(.plain)
        .help(module.title)
        .accessibilityLabel(module.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .onHover { hovering in
            hoveredTabID = hovering ? module.id : (hoveredTabID == module.id ? nil : hoveredTabID)
        }
    }

    private var moduleContent: some View {
        ZStack {
            if let module = activeModule {
                module.expandedContentErased()
                    .id(module.id)
                    .transition(reduceMotion ? .opacity : .asymmetric(
                        insertion: .opacity.combined(with: .offset(y: 6)),
                        removal: .opacity.combined(with: .offset(y: -4))
                    ))
            } else {
                emptyState
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .animation(.easeInOut(duration: 0.18), value: selectedModuleID)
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
