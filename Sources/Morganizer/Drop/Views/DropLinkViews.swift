import AppKit
import SwiftUI
import UniformTypeIdentifiers


// MARK: - Link

struct LinkPanel: View {
    let link: DropLinkState
    @State private var copied = false
    var body: some View {
        HStack(spacing: Space.l) {
            Group {
                if let qr = link.qr { Image(nsImage: qr).interpolation(.none).resizable() }
                else { Image(systemName: "qrcode").font(.system(size: 40)) }
            }
            .frame(width: 84, height: 84)
            .padding(6)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white))
            .accessibilityLabel("QR code for the download link")
            VStack(alignment: .leading, spacing: 5) {
                Text("Open this on the other device").font(.system(size: 14, weight: .semibold))
                Text(link.url.absoluteString).font(.system(size: 11, design: .monospaced)).foregroundStyle(Ink.secondary)
                    .lineLimit(1).truncationMode(.middle).textSelection(.enabled)
                TimelineView(.periodic(from: .now, by: 15)) { ctx in
                    let mins = max(0, Int(link.expires.timeIntervalSince(ctx.date) / 60) + 1)
                    Text("\(link.names.count == 1 ? link.names[0] : "\(link.names.count) files") · \(DropFormat.bytes(link.bytes))"
                         + (link.downloads > 0 ? " · downloaded \(link.downloads)×" : "") + " · \(mins) min left")
                        .font(.system(size: 11)).foregroundStyle(Ink.tertiary).lineLimit(1).monospacedDigit()
                }
                HStack(spacing: 6) {
                    Button(copied ? "Copied" : "Copy Link") {
                        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(link.url.absoluteString, forType: .string)
                        withAnimation(Motion.snappy) { copied = true }; haptic()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { withAnimation(Motion.snappy) { copied = false } }
                    }.buttonStyle(ChipButtonStyle(prominent: true, tint: Ink.drop))
                    Button("Stop Sharing") { DropModel.shared.stopLink() }.buttonStyle(ChipButtonStyle())
                    Spacer(minLength: 0)
                    Image(systemName: "lock.open").font(.system(size: 10)).foregroundStyle(Ink.tertiary)
                        .help("Same-network link. Not encrypted on the network; only someone with the link can download, and it expires.")
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxHeight: .infinity)
    }
}

