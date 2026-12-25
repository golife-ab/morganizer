import AppKit
import SwiftUI
import UniformTypeIdentifiers


// MARK: - Transfers

struct TransferRow: View {
    let t: DropTransfer
    var body: some View {
        HStack(spacing: Space.m) {
            ZStack(alignment: .bottomTrailing) {
                Group {
                    if let img = t.thumbnail { Image(nsImage: img).resizable().aspectRatio(contentMode: .fill) }
                    else if let u = t.urls.first { FileIcon(url: u, size: 36) }
                }
                .frame(width: 38, height: 38).clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                badge.offset(x: 4, y: 4)
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(t.title).font(.system(size: 13, weight: .semibold)).lineLimit(1).truncationMode(.middle)
                    Spacer(minLength: 4)
                    Label(t.method.short, systemImage: t.method.symbol).labelStyle(.titleAndIcon)
                        .font(.system(size: 10, weight: .semibold)).foregroundStyle(t.method.fast ? Ink.drop : Ink.secondary)
                        .padding(.horizontal, 6).frame(height: 16).background(Capsule().fill(Ink.fill))
                }
                Text(detail).font(.system(size: 11)).foregroundStyle(detailInk).lineLimit(1).monospacedDigit()
                    .contentTransition(.numericText())
                if !t.phase.finished { bar }
            }
            action
        }
        .frame(height: 50)
        .help(t.note ?? "")
    }

    @ViewBuilder private var badge: some View {
        switch t.phase {
        case .done: Image(systemName: "checkmark.circle.fill").symbolRenderingMode(.palette).foregroundStyle(.white, Ink.focus).font(.system(size: 15)).transition(.scale.combined(with: .opacity))
        case .declined, .failed: Image(systemName: "exclamationmark.circle.fill").symbolRenderingMode(.palette).foregroundStyle(.white, Ink.alarm).font(.system(size: 15))
        default: EmptyView()
        }
    }

    private var bar: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.12))
                if t.phase == .sending || t.progress > 0 {
                    Capsule().fill(Ink.drop).frame(width: max(4, g.size.width * t.progress))
                } else {
                    Capsule().fill(Ink.drop.opacity(0.5)).frame(width: g.size.width * 0.25).phaseAnimator([0, 1]) { v, p in v.offset(x: p * g.size.width * 0.75) } animation: { _ in .easeInOut(duration: 1.1) }
                }
            }
        }
        .frame(height: 3)
        .animation(.linear(duration: 0.1), value: t.progress)
    }

    private var detail: String {
        let name = t.device.name
        switch t.phase {
        case .preparing: return "Preparing…"
        case .connecting: return t.note?.hasSuffix("…") == true ? t.note! : "Connecting to \(name)…"
        case .waiting where t.method == .bluetoothPush: return "On the PC: Bluetooth icon › Receive a File"
        case .waiting where t.device.isPhone && t.pin != nil: return "Accept on \(name) · PIN \(t.pin!)"
        case .waiting where t.waitingLong: return "No answer yet. Check \(name)'s notifications"
        case .waiting: return "Waiting for \(name) to accept…"
        case .sending:
            var s = "\(DropFormat.bytes(t.bytes)) of \(DropFormat.bytes(t.totalBytes))"
            if t.speed > 0 { s += " · \(DropFormat.speed(t.speed))" }
            if let eta = t.eta { s += " · \(DropFormat.eta(eta))" }
            return s
        case .done:
            let secs = t.sendingSince.map { (t.finishedAt ?? Date()).timeIntervalSince($0) } ?? 0
            return "Sent to \(name) · \(DropFormat.bytes(t.totalBytes)) in \(DropFormat.duration(secs))"
        case .declined: return "\(name) declined"
        case .cancelled: return "Cancelled"
        case .failed(let m): return t.trouble?.summary(on: t.device.isPhone ? .android : .windows11) ?? m
        }
    }
    private var detailInk: Color {
        switch t.phase { case .failed, .declined: return Ink.alarm; case .done: return Ink.secondary; default: return Ink.secondary }
    }

    @ViewBuilder private var action: some View {
        let m = DropModel.shared
        switch t.phase {
        case .failed, .declined:
            HStack(spacing: 2) {
                if let trouble = t.trouble { helpChip("Fix This", trouble).padding(.trailing, 4) }
                Button { m.retry(t) } label: { Image(systemName: "arrow.clockwise").font(.system(size: 10, weight: .bold)) }
                    .buttonStyle(IconButtonStyle(size: 24, filled: true)).help("Try again")
                Button { m.dismiss(t) } label: { Image(systemName: "xmark").font(.system(size: 9, weight: .bold)) }
                    .buttonStyle(IconButtonStyle(size: 24)).help("Dismiss")
            }
        case .done, .cancelled:
            Button { m.dismiss(t) } label: { Image(systemName: "xmark").font(.system(size: 9, weight: .bold)) }
                .buttonStyle(IconButtonStyle(size: 24)).help("Dismiss")
        default:
            HStack(spacing: 6) {
                if t.phase == .waiting && t.waitingLong { helpChip("Help", t.method == .bluetoothPush ? .push : .declined) }
                if t.phase == .sending && t.method == .bluetooth { helpChip("Speed Up", .slow) }
                if t.phase == .sending && t.slowGoing {
                    Button("Use Link") { m.switchToLink(t) }.buttonStyle(ChipButtonStyle()).fixedSize()
                        .help("Stops this send and makes a download link for the same files, which is usually faster. Starts from the beginning.")
                }
                Button { m.cancel(t) } label: { Image(systemName: "xmark").font(.system(size: 9.5, weight: .bold)) }
                    .buttonStyle(IconButtonStyle(size: 24, filled: true)).help("Cancel")
            }
        }
    }

    private func helpChip(_ title: String, _ trouble: DropTrouble) -> some View {
        Button(title) { DropModel.shared.showGuide(trouble, phone: t.device.isPhone) }.buttonStyle(ChipButtonStyle()).fixedSize()
    }
}

