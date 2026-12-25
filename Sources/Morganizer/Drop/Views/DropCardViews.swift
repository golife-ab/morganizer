import AppKit
import SwiftUI
import UniformTypeIdentifiers


// MARK: - Card

struct DropCard: View {
    var body: some View {
        let m = DropModel.shared
        VStack(spacing: Space.s) {
            if let trouble = m.guide {
                DropGuide(trouble: trouble).transition(.materialize)
            } else if let link = m.link {
                LinkPanel(link: link).transition(.materialize)
            } else if let invite = m.phoneInvite {
                PhonePanel(invite: invite).transition(.materialize)
            } else {
                ForEach(m.transfers.prefix(2)) { t in
                    TransferRow(t: t).transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .opacity))
                }
                if !m.staged.isEmpty { StagedRow().transition(.opacity) }
                if !m.staged.isEmpty || m.transfers.isEmpty { DevicePicker(armed: !m.staged.isEmpty) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(Motion.pick(Motion.morph), value: m.transfers.count)
        .onAppear { if P.dropAutoDiscover { m.beginDiscovery() } }
        .onDisappear { if P.dropAutoDiscover { m.endDiscovery() } }
    }
}

/// The files waiting to be sent.
struct StagedRow: View {
    var body: some View {
        let m = DropModel.shared
        HStack(spacing: Space.m) {
            ZStack {
                ForEach(Array(m.staged.prefix(3).enumerated()), id: \.element) { i, url in
                    FileIcon(url: url, size: 32).rotationEffect(.degrees(Double(i) * 7 - 7)).offset(x: CGFloat(i) * 4)
                }
            }
            .frame(width: 44, height: 36)
            VStack(alignment: .leading, spacing: 1) {
                Text(m.staged.count == 1 ? m.staged[0].lastPathComponent : "\(m.staged.count) items")
                    .font(.system(size: 13, weight: .semibold)).lineLimit(1).truncationMode(.middle)
                Text(DropFormat.bytes(m.stagedBytes) + (m.staged.contains { $0.hasDirectoryPath } ? " · folders go to PCs as .zip" : ""))
                    .font(.system(size: 11)).foregroundStyle(Ink.tertiary).monospacedDigit()
            }
            Spacer(minLength: 8)
            Button { m.clearStaged() } label: { Image(systemName: "xmark").font(.system(size: 9.5, weight: .bold)) }
                .buttonStyle(IconButtonStyle(size: 24, filled: true)).help("Clear")
        }
        .frame(height: 44)
    }
}

