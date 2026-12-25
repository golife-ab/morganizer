import AppKit
import SwiftUI

struct SystemProcessSection: View {
    @ObservedObject var module: SystemModule

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            header
            if let pending = module.pendingForceQuit {
                forceQuitConfirm(pending)
            } else if module.rankedProcesses.isEmpty {
                Text("Reading processes…")
                    .font(.system(size: 11))
                    .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            } else {
                VStack(spacing: 2) {
                    ForEach(module.rankedProcesses) { process in
                        SystemProcessRow(module: module, process: process)
                    }
                }
            }
            if let failure = module.lastTerminationFailure {
                Text(failure)
                    .font(.system(size: 10))
                    .foregroundStyle(Color.orange.opacity(0.9))
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var header: some View {
        HStack(spacing: MorganizerTheme.Spacing.sm) {
            Text("Top processes")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
            Spacer(minLength: 0)
            sortControl
        }
    }

    private var sortControl: some View {
        HStack(spacing: 2) {
            ForEach(SystemProcessSort.allCases) { sort in
                Button(sort.title) {
                    module.setProcessSort(sort)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(module.processSort == sort ? .white : MorganizerTheme.ColorToken.secondaryText)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background {
                    Capsule()
                        .fill(module.processSort == sort ? MorganizerTheme.ColorToken.tabSelected : .clear)
                }
            }
        }
        .padding(2)
        .background(.white.opacity(0.08), in: Capsule())
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Sort processes")
    }

    private func forceQuitConfirm(_ process: SystemProcessSample) -> some View {
        HStack(spacing: MorganizerTheme.Spacing.sm) {
            Text("Force Quit \(process.name)?")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
            Spacer(minLength: 0)
            Button("Cancel") {
                module.cancelForceQuit()
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
            Button("Force Quit") {
                module.confirmForceQuit()
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Color.orange)
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

private struct SystemProcessRow: View {
    @ObservedObject var module: SystemModule
    let process: SystemProcessSample

    var body: some View {
        HStack(spacing: 6) {
            SystemProcessIcon(pid: process.pid)
            Text(process.name)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white)
                .lineLimit(1)
            Spacer(minLength: 4)
            Text(process.memoryText)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(module.processSort == .memory ? .white : MorganizerTheme.ColorToken.secondaryText)
                .monospacedDigit()
                .frame(width: 52, alignment: .trailing)
            Text(process.cpuText)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(module.processSort == .cpu ? .white : MorganizerTheme.ColorToken.secondaryText)
                .monospacedDigit()
                .frame(width: 36, alignment: .trailing)
            trailingAction
        }
        .padding(.horizontal, 6)
        .frame(height: 20)
        .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(process.name), \(process.memoryText), \(process.cpuText)")
    }

    @ViewBuilder
    private var trailingAction: some View {
        if process.isProtected {
            Text("Protected")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
                .frame(width: 58, alignment: .trailing)
        } else {
            HStack(spacing: 4) {
                Button("Quit") {
                    module.requestQuit(pid: process.pid)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(MorganizerTheme.ColorToken.accent)
                Button {
                    module.requestForceQuit(pid: process.pid)
                } label: {
                    Image(systemName: "xmark.circle")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Color.orange.opacity(0.9))
                }
                .buttonStyle(.plain)
                .help("Force Quit")
                .accessibilityLabel("Force Quit \(process.name)")
            }
            .frame(width: 58, alignment: .trailing)
        }
    }
}

private struct SystemProcessIcon: View {
    let pid: Int32

    var body: some View {
        Group {
            if let icon = NSRunningApplication(processIdentifier: pid)?.icon {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
            } else {
                Image(systemName: "app.fill")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(MorganizerTheme.ColorToken.secondaryText)
            }
        }
        .frame(width: 14, height: 14)
        .accessibilityHidden(true)
    }
}
