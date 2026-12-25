import SwiftUI

struct WindowControlCompactView: View {
    @ObservedObject var module: WindowControlModule

    var body: some View {
        Text("Windows")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.white)
            .lineLimit(1)
    }
}

struct WindowControlExpandedView: View {
    @ObservedObject var module: WindowControlModule

    var body: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.sm) {
            Text("Window shortcuts")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
            shortcutRow("Move to next display", WindowControlShortcut.moveDisplay)
            shortcutRow("Force 16:9", WindowControlShortcut.sixteenNine)
            shortcutRow("Center on display", WindowControlShortcut.center)
            if !module.isAccessibilityTrusted {
                permissionBanner
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, MorganizerTheme.Spacing.sm)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear { module.refreshAccessibilityStatus() }
    }

    private var permissionBanner: some View {
        HStack(spacing: MorganizerTheme.Spacing.sm) {
            Image(systemName: "accessibility")
            Text("Allow Accessibility access to move and resize windows.")
                .font(.system(size: 12))
            Spacer(minLength: 0)
            Button("Open Accessibility Settings") {
                module.openAccessibilitySettings()
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(MorganizerTheme.ColorToken.accent)
            .fixedSize()
        }
        .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
        .frame(minHeight: 28)
    }

    private func shortcutRow(_ title: String, _ shortcut: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 13))
                .foregroundStyle(.white)
            Spacer(minLength: 0)
            Text(shortcut)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
        }
        .frame(minHeight: 24)
    }
}

struct WindowControlSettingsView: View {
    @ObservedObject var module: WindowControlModule

    var body: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.sm) {
            Text("Windows")
                .font(.headline)
            Text("Global shortcuts act on the focused window of the frontmost app. Moving, 16:9 resizing, and centering need Accessibility access.")
                .font(.subheadline)
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            LabeledContent("Move to next display") {
                Text(WindowControlShortcut.moveDisplay)
                    .fontWeight(.medium)
            }
            LabeledContent("Force 16:9") {
                Text(WindowControlShortcut.sixteenNine)
                    .fontWeight(.medium)
            }
            LabeledContent("Center on display") {
                Text(WindowControlShortcut.center)
                    .fontWeight(.medium)
            }
            if !module.isAccessibilityTrusted {
                Text("Accessibility access is currently off.")
                    .font(.subheadline)
                    .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                Button("Open Accessibility Settings") {
                    module.openAccessibilitySettings()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { module.refreshAccessibilityStatus() }
    }
}
