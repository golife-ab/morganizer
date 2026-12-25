import AppKit
import SwiftUI

public enum AccessibilitySetupStyle {
    case settings
    case window
}

/// Shared drag-to-Accessibility card used in Settings and the setup window.
public struct AccessibilitySetupView: View {
    @ObservedObject var state: AccessibilitySetupState
    var style: AccessibilitySetupStyle
    var onOpenSetupWindow: (() -> Void)?

    public init(
        state: AccessibilitySetupState,
        style: AccessibilitySetupStyle = .settings,
        onOpenSetupWindow: (() -> Void)? = nil
    ) {
        self.state = state
        self.style = style
        self.onOpenSetupWindow = onOpenSetupWindow
    }

    public var body: some View {
        Group {
            if state.isTrusted {
                grantedStatus
            } else {
                setupCard
            }
        }
        .animation(.easeInOut(duration: 0.28), value: state.isTrusted)
        .onAppear { state.appear() }
        .onDisappear { state.disappear() }
    }

    private var grantedStatus: some View {
        Group {
            if style == .window {
                grantedWindowConfirmation
            } else {
                AccessibilityEnabledPill()
            }
        }
        .transition(.opacity.combined(with: .scale(scale: 0.98)))
    }

    private var grantedWindowConfirmation: some View {
        VStack(spacing: MorganizerTheme.Spacing.md) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 42, weight: .semibold))
                .foregroundStyle(Color.green)
            Text("Accessibility Enabled")
                .font(.title2.weight(.semibold))
            Text("Morganizer can now control windows, read titles, and lock the keyboard while you clean it.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, MorganizerTheme.Spacing.xl)
    }

    private var setupCard: some View {
        VStack(alignment: .leading, spacing: style == .window ? MorganizerTheme.Spacing.lg : MorganizerTheme.Spacing.md) {
            header
            stepList
            dragCard
            footerButtons
        }
        .padding(style == .window ? MorganizerTheme.Spacing.lg : MorganizerTheme.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: MorganizerTheme.Radius.card, style: .continuous)
                .fill(Color.primary.opacity(style == .window ? 0.04 : 0.03))
        }
        .overlay {
            RoundedRectangle(cornerRadius: MorganizerTheme.Radius.card, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        }
        .transition(.opacity)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.xxs) {
            Text("Drag to Accessibility")
                .font(style == .window ? .title3.weight(.semibold) : .headline)
            Text("Morganizer needs Accessibility access for window control, window undo, keyboard cleaning, and clipboard titles.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var stepList: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.sm) {
            stepRow(
                number: 1,
                text: "Click Open Accessibility Settings."
            )
            Button("Open Accessibility Settings") {
                state.openAccessibilitySettings()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(style == .window ? .regular : .small)

            stepRow(
                number: 2,
                text: "Drag the Morganizer icon below straight into the Accessibility list, or turn it on if it is already listed."
            )
        }
    }

    private func stepRow(number: Int, text: String) -> some View {
        HStack(alignment: .top, spacing: MorganizerTheme.Spacing.sm) {
            Text("\(number)")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 18, height: 18)
                .background(Circle().fill(Color.accentColor))
            Text(text)
                .font(.subheadline)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var dragCard: some View {
        VStack(spacing: MorganizerTheme.Spacing.sm) {
            ZStack {
                RoundedRectangle(cornerRadius: MorganizerTheme.Radius.button, style: .continuous)
                    .strokeBorder(
                        Color.secondary.opacity(0.55),
                        style: StrokeStyle(lineWidth: 1.4, dash: [5, 4])
                    )
                VStack(spacing: MorganizerTheme.Spacing.xs) {
                    Image(nsImage: state.appIcon)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: iconSide, height: iconSide)
                        .shadow(color: .black.opacity(0.18), radius: 6, y: 2)
                    Text(state.bundle.canDragToAccessibilityList ? "Morganizer" : "Morganizer executable")
                        .font(.system(size: 12, weight: .semibold))
                    Text(dragHint)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(MorganizerTheme.Spacing.md)
                AccessibilityAppDragRepresentable(
                    bundleURL: state.bundle.canDragToAccessibilityList ? state.bundle.dragURL : nil,
                    icon: state.appIcon,
                    enabled: state.bundle.canDragToAccessibilityList
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity)
            .frame(height: style == .window ? 148 : 124)
            .contentShape(RoundedRectangle(cornerRadius: MorganizerTheme.Radius.button, style: .continuous))
            .help(state.bundle.canDragToAccessibilityList
                  ? "Drag Morganizer into the Accessibility list"
                  : "Drag is available when Morganizer is running as an app")
        }
    }

    private var iconSide: CGFloat {
        style == .window ? 64 : 52
    }

    private var dragHint: String {
        if state.bundle.canDragToAccessibilityList {
            return "Drag this icon into Accessibility"
        }
        return "Running outside an app bundle. Reveal in Finder, then add Morganizer in Accessibility Settings."
    }

    private var footerButtons: some View {
        HStack(spacing: MorganizerTheme.Spacing.md) {
            Button("Reveal in Finder") {
                state.revealInFinder()
            }
            .buttonStyle(.plain)
            .font(.subheadline)
            .foregroundStyle(.secondary)

            Spacer(minLength: 0)

            if style == .settings, let onOpenSetupWindow {
                Button("Set up Accessibility") {
                    onOpenSetupWindow()
                }
                .buttonStyle(.plain)
                .font(.subheadline.weight(.semibold))
            }
        }
    }
}

public struct AccessibilityEnabledPill: View {
    public init() {}

    public var body: some View {
        HStack(spacing: MorganizerTheme.Spacing.xs) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Color.green)
            Text("Accessibility Enabled")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color.green)
        }
        .padding(.horizontal, MorganizerTheme.Spacing.md)
        .padding(.vertical, MorganizerTheme.Spacing.xs)
        .background(Color.green.opacity(0.12), in: Capsule())
        .overlay {
            Capsule().strokeBorder(Color.green.opacity(0.28), lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Accessibility Enabled")
    }
}

/// Owns setup state for Settings tabs so each visible pane polls independently.
struct AccessibilitySettingsStatusView: View {
    var showsSetupButton = true
    @StateObject private var state = AccessibilitySetupState()

    var body: some View {
        AccessibilitySetupView(
            state: state,
            style: .settings,
            onOpenSetupWindow: showsSetupButton
                ? { AccessibilitySetupCoordinator.shared.openFromUserAction() }
                : nil
        )
    }
}
