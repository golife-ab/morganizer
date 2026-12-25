import SwiftUI

struct FocusCompactView: View {
    @ObservedObject var module: FocusModule

    var body: some View {
        HStack(spacing: MorganizerTheme.Spacing.xs) {
            Image(systemName: module.phase == .running ? "timer" : "timer.circle")
                .foregroundStyle(MorganizerTheme.ColorToken.accent)
                .font(.system(size: 12, weight: .semibold))
            Text(FocusTimeFormatting.clockString(totalSeconds: module.remainingSeconds))
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white)
                .lineLimit(1)
            if module.phase == .running {
                Text("·")
                    .foregroundStyle(MorganizerTheme.ColorToken.accent)
            }
        }
    }
}

struct FocusExpandedView: View {
    @ObservedObject var module: FocusModule

    var body: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.md) {
            timerCard
            presetRow
            controlsRow
            calendarRow
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var timerCard: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.xs) {
            Text(module.selectedPreset.title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
            Text(FocusTimeFormatting.clockString(totalSeconds: module.remainingSeconds))
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .monospacedDigit()
                .lineLimit(1)
            Text(phaseLabel)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(MorganizerTheme.ColorToken.accent.opacity(0.9))
        }
        .padding(MorganizerTheme.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: MorganizerTheme.Radius.button, style: .continuous)
                .fill(MorganizerTheme.ColorToken.tabSelected)
        )
    }

    private var phaseLabel: String {
        switch module.phase {
        case .idle: return "Ready"
        case .running: return "Running"
        case .paused: return "Paused"
        }
    }

    private var presetRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: MorganizerTheme.Spacing.xs) {
                ForEach(FocusTimerPreset.catalog) { preset in
                    Button {
                        module.selectPreset(preset)
                    } label: {
                        Text(preset.title)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(
                                module.selectedPreset == preset ? Color.white : MorganizerTheme.ColorToken.secondaryText
                            )
                            .padding(.horizontal, MorganizerTheme.Spacing.sm)
                            .padding(.vertical, MorganizerTheme.Spacing.xxs)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(
                                        module.selectedPreset == preset
                                            ? MorganizerTheme.ColorToken.tabSelected
                                            : Color.white.opacity(0.06)
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var controlsRow: some View {
        HStack(spacing: MorganizerTheme.Spacing.md) {
            IconButton(systemImage: "arrow.counterclockwise", accessibilityLabel: "Reset timer") {
                module.resetTimer()
            }

            IconButton(
                systemImage: module.phase == .running ? "pause.fill" : "play.fill",
                accessibilityLabel: module.phase == .running ? "Pause timer" : "Start timer"
            ) {
                if module.phase == .running {
                    module.pauseTimer()
                } else {
                    module.startTimer()
                }
            }

            Spacer(minLength: 0)
        }
    }

    private var calendarRow: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.xxs) {
            Text("Next on calendar")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
            if module.calendarAccessNotDetermined {
                Button("Allow calendar access") {
                    module.requestCalendarAccess()
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(MorganizerTheme.ColorToken.accent)
            } else if module.calendarAccessDenied {
                Text("Calendar access denied. Enable in System Settings to see upcoming events.")
                    .font(.system(size: 12))
                    .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                    .lineLimit(2)
            } else if module.nextEvent.isEmpty {
                Text("No upcoming events in the next day.")
                    .font(.system(size: 12))
                    .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                    .lineLimit(1)
            } else {
                Text("\(module.nextEvent.title) · \(nextEventTime)")
                    .font(.system(size: 12))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
    }

    private var nextEventTime: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter.string(from: module.nextEvent.startDate)
    }
}

struct FocusSettingsView: View {
    @ObservedObject var module: FocusModule

    var body: some View {
        VStack(alignment: .leading, spacing: MorganizerTheme.Spacing.sm) {
            Text("Focus")
                .font(.headline)
            Text("Pomodoro-style countdown with optional next-calendar-event preview via EventKit. Timer updates live while the module is enabled.")
                .font(.subheadline)
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
            if module.calendarAccessNotDetermined {
                Button("Allow calendar access") {
                    module.requestCalendarAccess()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}