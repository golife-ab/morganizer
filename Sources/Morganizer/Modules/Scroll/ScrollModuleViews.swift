import SwiftUI

struct ScrollCompactView: View {
    @ObservedObject var module: ScrollModule

    var body: some View {
        Text(module.invertMouseScroll ? "Mouse inverted" : "Scroll")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.white)
            .lineLimit(1)
    }
}

struct ScrollExpandedView: View {
    @ObservedObject var module: ScrollModule

    var body: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.sm) {
            Toggle(isOn: invertBinding) {
                Text("Invert mouse scroll")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white)
            }
            .toggleStyle(.switch)
            .controlSize(.small)
            .tint(MorganizerTheme.ColorToken.accent)

            Text("Reverses vertical mouse-wheel scrolling. Trackpad scrolling keeps the system Natural scrolling setting.")
                .font(.system(size: 12))
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            if module.accessibilityNeeded {
                permissionBanner
            } else if module.tapFailed {
                Text("Scroll inversion could not start. Try again after granting Accessibility.")
                    .font(.system(size: 12))
                    .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, MorganizerTheme.Spacing.sm)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear { module.refreshAccessibilityStatus() }
    }

    private var invertBinding: Binding<Bool> {
        Binding(
            get: { module.invertMouseScroll },
            set: { module.setInvertMouseScroll($0) }
        )
    }

    private var permissionBanner: some View {
        HStack(spacing: MorganizerTheme.Spacing.sm) {
            Image(systemName: "accessibility")
            Text("Allow Accessibility access to invert mouse-wheel scrolling.")
                .font(.system(size: 12))
            Spacer(minLength: 0)
            Button("Set Up Accessibility") {
                AccessibilitySetupCoordinator.shared.openFromUserAction()
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(MorganizerTheme.ColorToken.accent)
            .fixedSize()
        }
        .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
        .frame(minHeight: 28)
    }
}

struct ScrollSettingsView: View {
    @ObservedObject var module: ScrollModule

    var body: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.sm) {
            Text("Scroll")
                .font(.headline)
            Toggle("Invert mouse scroll", isOn: invertBinding)
            Text("When on, vertical mouse-wheel direction is reversed. Trackpad scrolling is unchanged and still follows System Settings. Horizontal scrolling is not inverted. This needs Accessibility access.")
                .font(.subheadline)
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            if module.accessibilityNeeded {
                Text("Accessibility access is required while mouse-wheel inversion is on.")
                    .font(.subheadline)
                    .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                Button("Set up Accessibility") {
                    module.requestAccessibilityAccess()
                    AccessibilitySetupCoordinator.shared.openFromUserAction()
                }
            } else if module.tapFailed {
                Text("Scroll inversion could not start. Grant Accessibility, then turn the setting off and on.")
                    .font(.subheadline)
                    .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
            }
            AccessibilitySettingsStatusView()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { module.refreshAccessibilityStatus() }
    }

    private var invertBinding: Binding<Bool> {
        Binding(
            get: { module.invertMouseScroll },
            set: { module.setInvertMouseScroll($0) }
        )
    }
}
