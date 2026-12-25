import SwiftUI

struct SystemCompactView: View {
    @ObservedObject var module: SystemModule

    var body: some View {
        if let status = module.compactStatusText {
            HStack(spacing: MorganizerTheme.Spacing.xs) {
                Image(systemName: module.keyboardCleaningActive ? "keyboard" : "moon.zzz.fill")
                    .foregroundStyle(MorganizerTheme.ColorToken.accent)
                    .font(.system(size: 12, weight: .semibold))
                Text(status)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
        } else {
            EmptyView()
        }
    }
}

struct SystemCompactLiveLeading: View {
    @ObservedObject var module: SystemModule

    var body: some View {
        Image(systemName: module.keyboardCleaningActive ? "keyboard" : "moon.zzz.fill")
            .foregroundStyle(MorganizerTheme.ColorToken.accent)
            .font(.system(size: 12, weight: .semibold))
            .accessibilityHidden(true)
    }
}

struct SystemCompactLiveTrailing: View {
    @ObservedObject var module: SystemModule

    var body: some View {
        Text(module.keyboardCleaningActive ? "\(module.keyboardCleaningRemainingSeconds)s" : "Awake")
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }
}

struct SystemExpandedView: View {
    @ObservedObject var module: SystemModule

    private var showsStatus: Bool {
        module.keyboardCleaningActive || module.accessibilityNeeded || module.keyboardLockFailed
    }

    var body: some View {
        VStack(alignment: .leading, spacing: showsStatus ? 6 : 12) {
            gaugeRow
                .frame(maxHeight: .infinity)
            toggleRow
            if module.keyboardCleaningActive {
                keyboardUnlockRow
            } else if module.accessibilityNeeded {
                accessibilityPrompt
            } else if module.keyboardLockFailed {
                Text("Keyboard lock could not start. Try again after granting Accessibility.")
                    .font(.system(size: 11))
                    .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var gaugeRow: some View {
        HStack(spacing: MorganizerTheme.Spacing.md) {
            SystemRingGauge(
                title: "CPU",
                color: .mint,
                fraction: module.metrics.cpuFraction,
                percentText: module.metrics.cpuReady ? "\(module.metrics.cpuPercent)%" : "—",
                detail: cpuDetail
            )
            SystemRingGauge(
                title: "Memory",
                color: .cyan,
                fraction: module.metrics.memoryFraction ?? 0,
                percentText: module.metrics.memoryPercentText,
                detail: nil
            )
            .accessibilityLabel("Memory pressure")
            SystemRingGauge(
                title: "Disk",
                color: .orange,
                fraction: module.metrics.diskFraction,
                percentText: "\(module.metrics.diskPercent)%",
                detail: diskDetail
            )
        }
        .frame(maxWidth: .infinity)
    }

    private var cpuDetail: String {
        module.metrics.processorCount > 0 ? "\(module.metrics.processorCount) cores" : "CPU"
    }

    private var diskDetail: String {
        guard module.metrics.diskTotalBytes > 0 else { return "Disk" }
        return "\(SystemMetricsFormatting.gigabytes(module.metrics.diskUsedBytes)) / \(SystemMetricsFormatting.gigabytes(module.metrics.diskTotalBytes))"
    }

    private var toggleRow: some View {
        HStack(spacing: MorganizerTheme.Spacing.md) {
            systemToggle("Prevent Sleep", icon: "moon.zzz.fill", isOn: Binding(
                get: { module.preventSleepEnabled },
                set: module.setPreventSleepEnabled
            ))
            systemToggle("Keyboard Cleaning", icon: "keyboard", isOn: Binding(
                get: { module.keyboardCleaningActive },
                set: module.setKeyboardCleaningEnabled
            ))
        }
    }

    private func systemToggle(_ title: String, icon: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            HStack(spacing: MorganizerTheme.Spacing.sm) {
                Image(systemName: icon)
                    .foregroundStyle(isOn.wrappedValue ? MorganizerTheme.ColorToken.accent : .white)
                Text(title)
                Spacer(minLength: 0)
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(.white)
        }
        .toggleStyle(.switch)
        .controlSize(.small)
        .tint(MorganizerTheme.ColorToken.accent)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .frame(height: 36)
        .background(.white.opacity(0.08), in: Capsule())
        .overlay {
            Capsule().strokeBorder(MorganizerTheme.specularBorder, lineWidth: 0.5)
                .allowsHitTesting(false)
        }
    }

    private var keyboardUnlockRow: some View {
        HStack(spacing: MorganizerTheme.Spacing.md) {
            Text("Keyboard locked · \(module.keyboardCleaningRemainingSeconds)s")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
            Button("Unlock") {
                module.unlockKeyboardCleaning()
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(MorganizerTheme.ColorToken.accent)
            Text("Hold to unlock")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                .padding(.horizontal, MorganizerTheme.Spacing.sm)
                .padding(.vertical, MorganizerTheme.Spacing.xxs)
                .background(
                    Capsule(style: .continuous)
                        .fill(MorganizerTheme.ColorToken.tabSelected)
                )
                .overlay(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(MorganizerTheme.ColorToken.accent.opacity(0.35))
                        .frame(width: max(8, 108 * module.holdUnlockProgress))
                }
                .onLongPressGesture(
                    minimumDuration: module.holdToUnlockDuration,
                    pressing: { pressing in
                        if pressing {
                            module.beginHoldToUnlock()
                        } else {
                            module.cancelHoldToUnlock()
                        }
                    },
                    perform: {
                        module.unlockKeyboardCleaning()
                    }
                )
            Spacer(minLength: 0)
        }
    }

    private var accessibilityPrompt: some View {
        HStack(spacing: MorganizerTheme.Spacing.md) {
            Text("Allow key blocking while cleaning. Mouse clicks still work.")
                .font(.system(size: 12))
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button("Allow Accessibility") {
                module.requestAccessibilityAccess()
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(MorganizerTheme.ColorToken.accent)
            .fixedSize()
        }
    }
}

struct SystemSettingsView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.sm) {
            Text("System")
                .font(.headline)
            Text("Live CPU, memory, and disk gauges. Prevent Sleep keeps the display awake. Keyboard Cleaning ignores keys for a short countdown and always offers click or hold to unlock.")
                .font(.subheadline)
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct SystemRingGauge: View {
    let title: String
    let color: Color
    let fraction: Double
    let percentText: String
    let detail: String?

    var body: some View {
        VStack(spacing: 5) {
            ZStack {
                Circle()
                    .strokeBorder(color.opacity(0.16), lineWidth: 7)
                Circle()
                    .inset(by: 3.5)
                    .trim(from: 0, to: fraction)
                    .stroke(
                        color.gradient,
                        style: StrokeStyle(lineWidth: 7, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 0.45), value: fraction)
                VStack(spacing: 2) {
                    Text(percentText)
                        .font(.system(size: 23, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .monospacedDigit()
                    Text(title.uppercased())
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(0.6)
                        .foregroundStyle(color)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.horizontal, 10)
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 88, maxHeight: 88)
            // Reserve one line so all three rings stay aligned at constrained heights.
            Text(detail ?? " ")
                .font(.system(size: 12, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .layoutPriority(1)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(detail.map { "\(percentText), \($0)" } ?? percentText)
    }
}
