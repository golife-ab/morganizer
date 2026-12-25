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

struct SystemExpandedView: View {
    @ObservedObject var module: SystemModule

    var body: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.md) {
            gaugeRow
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
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var gaugeRow: some View {
        HStack(spacing: MorganizerTheme.Spacing.lg) {
            SystemRingGauge(
                title: "CPU",
                fraction: module.metrics.cpuFraction,
                percentText: module.metrics.cpuReady ? "\(module.metrics.cpuPercent)%" : "—",
                detail: cpuDetail
            )
            SystemRingGauge(
                title: "MEM",
                fraction: module.metrics.memoryFraction,
                percentText: "\(module.metrics.memoryPercent)%",
                detail: memoryDetail
            )
            SystemRingGauge(
                title: "DISK",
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

    private var memoryDetail: String {
        guard module.metrics.memoryTotalBytes > 0 else { return "Memory" }
        return "\(SystemMetricsFormatting.gigabytes(module.metrics.memoryUsedBytes)) / \(SystemMetricsFormatting.gigabytes(module.metrics.memoryTotalBytes))"
    }

    private var diskDetail: String {
        guard module.metrics.diskTotalBytes > 0 else { return "Disk" }
        return "\(SystemMetricsFormatting.gigabytes(module.metrics.diskUsedBytes)) / \(SystemMetricsFormatting.gigabytes(module.metrics.diskTotalBytes))"
    }

    private var toggleRow: some View {
        HStack(spacing: MorganizerTheme.Spacing.md) {
            SystemToggleChip(
                title: "Prevent Sleep",
                systemImage: "moon.zzz.fill",
                isOn: module.preventSleepEnabled
            ) {
                module.togglePreventSleep()
            }
            SystemToggleChip(
                title: "Keyboard Cleaning",
                systemImage: "keyboard",
                isOn: module.keyboardCleaningActive
            ) {
                module.toggleKeyboardCleaning()
            }
            Spacer(minLength: 0)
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
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.xs) {
            Text("Keyboard Cleaning needs Accessibility access so Morganizer can ignore key presses while you wipe the keys. Mouse clicks still work, and the lock always times out.")
                .font(.system(size: 11))
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            Button("Allow Accessibility") {
                module.requestAccessibilityAccess()
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(MorganizerTheme.ColorToken.accent)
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
    let fraction: Double
    let percentText: String
    let detail: String

    var body: some View {
        VStack(spacing: MorganizerTheme.Spacing.xs) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.10), lineWidth: 8)
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(
                        MorganizerTheme.ColorToken.accent,
                        style: StrokeStyle(lineWidth: 8, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 0.45), value: fraction)
                VStack(spacing: 2) {
                    Text(percentText)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .monospacedDigit()
                    Text(title)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                }
            }
            .frame(width: 78, height: 78)
            Text(detail)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, MorganizerTheme.Spacing.sm)
        .background(
            RoundedRectangle(cornerRadius: MorganizerTheme.Radius.button, style: .continuous)
                .fill(MorganizerTheme.ColorToken.tabSelected)
        )
    }
}

private struct SystemToggleChip: View {
    let title: String
    let systemImage: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: MorganizerTheme.Spacing.xs) {
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .semibold))
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(isOn ? Color.white : MorganizerTheme.ColorToken.secondaryText)
            .padding(.horizontal, MorganizerTheme.Spacing.sm)
            .padding(.vertical, MorganizerTheme.Spacing.xs)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isOn ? MorganizerTheme.ColorToken.accent.opacity(0.35) : Color.white.opacity(0.06))
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
