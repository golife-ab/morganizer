import SwiftUI

struct WindowControlCompactView: View {
    @ObservedObject var module: WindowControlModule

    var body: some View {
        Text(module.shortcuts.compactLabel)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }
}

struct WindowControlExpandedView: View {
    @ObservedObject var module: WindowControlModule

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.sm) {
                Text("Window shortcuts")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                ForEach(WindowControlAction.allCases, id: \.self) { action in
                    shortcutRow(action)
                }
                if !module.isAccessibilityTrusted {
                    permissionBanner
                }
            }
            .padding(.horizontal, MorganizerTheme.Spacing.sm)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .onAppear { module.refreshAccessibilityStatus() }
    }

    private var permissionBanner: some View {
        HStack(spacing: MorganizerTheme.Spacing.sm) {
            Image(systemName: "accessibility")
            Text("Allow Accessibility access to move and resize windows.")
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

    private func shortcutRow(_ action: WindowControlAction) -> some View {
        HStack {
            Text(action.overviewTitle)
                .font(.system(size: 13))
                .foregroundStyle(module.isActionEnabled(action) ? .white : MorganizerTheme.ColorToken.secondaryText)
            Spacer(minLength: 0)
            Text(module.isActionEnabled(action) ? module.shortcuts.displayString(for: action) : "Off")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
        }
        .frame(minHeight: 24)
    }
}

struct WindowControlSettingsView: View {
    @ObservedObject var module: WindowControlModule
    @State private var messages: [WindowControlAction: String] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.sm) {
            Text("Windows")
                .font(.headline)
            Text("Global shortcuts act on the focused window of the frontmost app. Click a shortcut to record a new combination. Snap, full screen, restore, and quarter actions can be turned off or left unbound. Hold Shift while dragging a window to snap to a highlighted zone. Moving, 16:9 resizing, centering, snapping, full screen, and restore need Accessibility access.")
                .font(.subheadline)
                .foregroundStyle(MorganizerTheme.ColorToken.settingsSecondaryText)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(WindowControlAction.allCases, id: \.self) { action in
                recorderRow(action)
            }
            Button("Reset to Defaults") {
                messages = module.resetShortcutsToDefaults()
            }
            Toggle("Symmetric resize", isOn: symmetricResizeBinding)
            Picker("Symmetric resize modifier", selection: symmetricResizeModifierBinding) {
                ForEach(WindowControlSymmetricResizeModifier.allCases) { modifier in
                    Text(modifier.settingsTitle).tag(modifier)
                }
            }
            .disabled(!module.symmetricResize.isEnabled)
            Text("Hold the chosen modifier while dragging a window edge or corner to resize around the window center. The opposite edge moves by the same amount. The window stays inside the visible screen and its minimum and maximum size.")
                .font(.subheadline)
                .foregroundStyle(MorganizerTheme.ColorToken.settingsSecondaryText)
                .fixedSize(horizontal: false, vertical: true)
            if module.resizeTapFailed {
                Text("Symmetric resize could not start. Grant Accessibility, then turn the setting off and on.")
                    .font(.subheadline)
                    .foregroundStyle(MorganizerTheme.ColorToken.settingsSecondaryText)
            }
            if module.arrowTapFailed || module.dragSnapTapFailed {
                Text("Window snap shortcuts or Shift-drag snap could not start. Grant Accessibility, then turn the Windows module off and on.")
                    .font(.subheadline)
                    .foregroundStyle(MorganizerTheme.ColorToken.settingsSecondaryText)
            }
            AccessibilitySettingsStatusView()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { module.refreshAccessibilityStatus() }
    }

    private func recorderRow(_ action: WindowControlAction) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if action.isSnapAction {
                Toggle(action.settingsTitle, isOn: enabledBinding(action))
            }
            LabeledContent(action.isSnapAction ? "Shortcut" : action.settingsTitle) {
                HStack(spacing: 8) {
                    ShortcutRecorder(
                        shortcut: module.shortcut(for: action),
                        onRecordingChanged: { recording in
                            if recording {
                                messages[action] = nil
                                module.beginShortcutRecording()
                            } else {
                                module.endShortcutRecording()
                            }
                        },
                        onRejected: { message in
                            messages[action] = message
                        },
                        onCommit: { candidate in
                            messages[action] = module.applyShortcut(candidate, for: action)
                        }
                    )
                    .disabled(action.isSnapAction && !module.isActionEnabled(action))
                    if action.isSnapAction {
                        Button("Clear") {
                            module.clearShortcut(for: action)
                            messages[action] = nil
                        }
                        .disabled(module.shortcut(for: action) == nil)
                    }
                }
            }
            if action.isSnapAction, module.shortcut(for: action) == nil, action.isQuarterAction {
                Text("Default chord: \(action.defaultChordLabel)")
                    .font(.caption)
                    .foregroundStyle(MorganizerTheme.ColorToken.settingsSecondaryText)
            }
            if let message = messages[action] ?? module.registrationFailureMessage(for: action) {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func enabledBinding(_ action: WindowControlAction) -> Binding<Bool> {
        Binding(
            get: { module.isActionEnabled(action) },
            set: { module.setActionEnabled($0, for: action) }
        )
    }

    private var symmetricResizeBinding: Binding<Bool> {
        Binding(
            get: { module.symmetricResize.isEnabled },
            set: { module.setSymmetricResizeEnabled($0) }
        )
    }

    private var symmetricResizeModifierBinding: Binding<WindowControlSymmetricResizeModifier> {
        Binding(
            get: { module.symmetricResize.modifier },
            set: { module.setSymmetricResizeModifier($0) }
        )
    }
}

private extension WindowControlAction {
    var isQuarterAction: Bool {
        switch self {
        case .snapTopLeftQuarter, .snapTopRightQuarter, .snapBottomLeftQuarter, .snapBottomRightQuarter:
            return true
        case .moveToNextDisplay, .forceSixteenNine, .center, .snapLeftHalf, .snapRightHalf,
             .enterFullScreen, .restorePreviousFrame:
            return false
        }
    }

    var defaultChordLabel: String {
        switch self {
        case .snapTopLeftQuarter: return "⌃⌥← + ⌃⌥↑"
        case .snapTopRightQuarter: return "⌃⌥→ + ⌃⌥↑"
        case .snapBottomLeftQuarter: return "⌃⌥← + ⌃⌥↓"
        case .snapBottomRightQuarter: return "⌃⌥→ + ⌃⌥↓"
        case .moveToNextDisplay, .forceSixteenNine, .center, .snapLeftHalf, .snapRightHalf,
             .enterFullScreen, .restorePreviousFrame:
            return ""
        }
    }
}
