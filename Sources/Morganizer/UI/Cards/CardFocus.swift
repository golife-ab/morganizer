import AppKit
import SwiftUI
import UniformTypeIdentifiers


// MARK: - Focus

struct FocusCard: View {
    @State private var custom = 30
    var body: some View {
        let a = Activities.shared
        if a.completed {
            HStack(spacing: Space.l) {
                Image(systemName: "checkmark.seal.fill").font(.system(size: 40)).foregroundStyle(Ink.focus)
                    .symbolEffect(.bounce, value: a.completed)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Session complete").font(.system(size: 16, weight: .semibold))
                    Text("Nice work. Take a short break.").font(.system(size: 12)).foregroundStyle(Ink.secondary)
                }
                Spacer()
                Button("Again") { a.start(minutes: max(1, Int(a.total / 60))) }.buttonStyle(ChipButtonStyle(prominent: true, tint: Ink.focus))
                Button("Done") { withAnimation(Motion.smooth) { a.reset() } }.buttonStyle(ChipButtonStyle())
            }
            .frame(maxHeight: .infinity)
        } else if a.hasTimer {
            HStack(spacing: Space.xl) {
                ZStack {
                    ProgressRing(progress: a.progress, tint: a.paused > 0 ? Ink.secondary : Ink.focus, lineWidth: 6)
                    Text(a.timerText).font(.system(size: 18, weight: .semibold, design: .rounded)).monospacedDigit()
                        .contentTransition(.numericText(countsDown: true))
                }
                .frame(width: 92, height: 92)
                VStack(alignment: .leading, spacing: 4) {
                    Text(a.paused > 0 ? "Paused" : "Focusing").font(.system(size: 16, weight: .semibold))
                    Text(a.paused > 0 ? "\(Int(ceil(a.remaining / 60))) min left" : "Ends at \(a.endsAt.formatted(date: .omitted, time: .shortened))")
                        .font(.system(size: 12)).foregroundStyle(Ink.secondary)
                    Spacer(minLength: 6)
                    HStack(spacing: Space.s) {
                        Button { a.togglePause() } label: { Image(systemName: a.paused > 0 ? "play.fill" : "pause.fill").font(.system(size: 13, weight: .semibold)) }
                            .buttonStyle(IconButtonStyle(size: 32, filled: true)).accessibilityLabel(a.paused > 0 ? "Resume" : "Pause")
                        Button("+5 min") { a.extend() }.buttonStyle(ChipButtonStyle())
                        Button("End") { withAnimation(Motion.smooth) { a.reset() } }.buttonStyle(ChipButtonStyle())
                        Spacer()
                        Button { a.awake.toggle() } label: { Image(systemName: a.awake ? "cup.and.saucer.fill" : "cup.and.saucer").font(.system(size: 11.5)) }
                            .buttonStyle(IconButtonStyle(size: 30, filled: a.awake))
                            .foregroundStyle(a.awake ? Ink.focus : Ink.secondary)
                            .help(a.awake ? "Keeping your Mac awake" : "Keep Mac awake during the session")
                    }
                }
                .frame(height: 92)
            }
            .frame(maxHeight: .infinity)
        } else {
            VStack(alignment: .leading, spacing: Space.m) {
                HStack(spacing: Space.m) {
                    Image(systemName: "timer").symbolRenderingMode(.monochrome).font(.system(size: 16, weight: .semibold)).foregroundStyle(Ink.focus)
                        .frame(width: 34, height: 34).background(Circle().fill(Ink.focus.opacity(0.15)))
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Start a focus session").font(.system(size: 14, weight: .semibold))
                        Text("The time stays in your menu bar.").font(.system(size: 12)).foregroundStyle(Ink.secondary)
                    }
                    Spacer()
                }
                HStack(spacing: 6) {
                    ForEach([15, 25, 50], id: \.self) { m in
                        Button("\(m) min") { withAnimation(Motion.smooth) { a.start(minutes: m) }; haptic() }.buttonStyle(ChipButtonStyle())
                    }
                    Spacer(minLength: 4)
                    HStack(spacing: 0) {
                        Button { custom = max(5, custom - 5) } label: { Image(systemName: "minus").font(.system(size: 10, weight: .bold)) }.buttonStyle(IconButtonStyle(size: 26))
                        Text("\(custom)").font(.system(size: 13, weight: .semibold, design: .rounded)).monospacedDigit().frame(width: 30)
                            .contentTransition(.numericText())
                        Button { custom = min(180, custom + 5) } label: { Image(systemName: "plus").font(.system(size: 10, weight: .bold)) }.buttonStyle(IconButtonStyle(size: 26))
                    }
                    .background(Capsule().fill(Ink.fill))
                    .accessibilityElement(children: .contain).accessibilityLabel("Length, \(custom) minutes")
                    .animation(Motion.snappy, value: custom)
                    Button("Start") { withAnimation(Motion.smooth) { a.start(minutes: custom) }; haptic() }.buttonStyle(ChipButtonStyle(prominent: true, tint: Ink.focus))
                }
            }
            .frame(maxHeight: .infinity)
        }
    }
}

