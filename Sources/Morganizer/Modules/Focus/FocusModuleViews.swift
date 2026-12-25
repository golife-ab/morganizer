import SwiftUI

struct FocusCompactView: View {
    @ObservedObject var module: FocusModule

    var body: some View {
        Text(FocusTimeFormatting.clockString(totalSeconds: module.remainingSeconds))
            .font(.system(size: 11, weight: .semibold, design: .monospaced))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }
}

struct FocusExpandedView: View {
    @ObservedObject var module: FocusModule

    var body: some View {
        VStack(spacing: 10) {
            presetRow
            HStack(spacing: 18) {
                Text(FocusTimeFormatting.clockString(totalSeconds: module.remainingSeconds))
                    .font(.system(size: 68, weight: .light, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(phaseLabel)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                Spacer(minLength: 0)
                controlsRow
            }
            .frame(height: 78)
            calendarRow
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var phaseLabel: String {
        switch module.phase {
        case .idle: return "Ready"
        case .running: return "Running"
        case .paused: return "Paused"
        }
    }

    private var presetRow: some View {
        HStack(spacing: 8) {
            ForEach(FocusTimerPreset.catalog) { preset in
                let selected = module.selectedPreset == preset
                Button {
                    module.selectPreset(preset)
                } label: {
                    Text(preset.title)
                        .font(.system(size: 13, weight: selected ? .semibold : .medium))
                        .foregroundStyle(selected ? Color.white : MorganizerTheme.ColorToken.secondaryText)
                        .frame(maxWidth: .infinity, minHeight: 30)
                        .background(selected ? MorganizerTheme.ColorToken.tabSelected : Color.clear, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    private var controlsRow: some View {
        HStack(spacing: MorganizerTheme.Spacing.md) {
            IconButton(systemImage: "arrow.counterclockwise", accessibilityLabel: "Reset timer") {
                module.resetTimer()
            }

            Button {
                if module.phase == .running {
                    module.pauseTimer()
                } else {
                    module.startTimer()
                }
            } label: {
                Image(systemName: module.phase == .running ? "pause.fill" : "play.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.black)
                    .frame(width: 52, height: 52)
                    .background(.white, in: Circle())
                    .padding(6)
                    .overlay {
                        Circle().stroke(.white.opacity(0.12), lineWidth: 3)
                        Circle()
                            .trim(from: 0, to: CGFloat(module.remainingSeconds) / CGFloat(module.selectedPreset.durationSeconds))
                            .stroke(MorganizerTheme.ColorToken.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(module.phase == .running ? "Pause timer" : "Start timer")
            .help(module.phase == .running ? "Pause timer" : "Start timer")
        }
    }

    private var calendarRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "calendar")
                .accessibilityLabel("Next on calendar")
            if module.calendarAccessNotDetermined {
                Button("Allow calendar access") {
                    module.requestCalendarAccess()
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(MorganizerTheme.ColorToken.accent)
            } else if module.calendarAccessDenied {
                Text("Calendar access denied. Enable it in System Settings.")
            } else if module.nextEvent.isEmpty {
                Text("No events in the next 24 hours")
            } else {
                Text("Next at \(nextEventTime)")
                    .fixedSize()
                Text(module.nextEvent.title)
                    .foregroundStyle(.white)
            }
        }
        .lineLimit(1)
        .font(.system(size: 13))
        .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
        .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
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