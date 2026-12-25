import AppKit
import SwiftUI
import UniformTypeIdentifiers


// MARK: - Phone

/// The code for a phone to scan. The files go over as soon as it does.
struct PhonePanel: View {
    let invite: DropPhoneInvite
    var body: some View {
        let m = DropModel.shared
        HStack(spacing: Space.l) {
            Group {
                if let qr = invite.qr { Image(nsImage: qr).interpolation(.none).resizable() }
                else { Image(systemName: "qrcode").font(.system(size: 40)) }
            }
            .frame(width: 104, height: 104)
            .padding(5)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white))
            .accessibilityLabel("QR code for the phone")
            VStack(alignment: .leading, spacing: 4) {
                Text("Scan with the phone's camera").font(.system(size: 14, weight: .semibold))
                Text(m.networkNote ?? "Tap the link it shows. Both need the same Wi-Fi.").font(.system(size: 11)).foregroundStyle(Ink.secondary)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    ProgressView().controlSize(.mini).scaleEffect(0.8).frame(width: 12, height: 12)
                    Text("\(m.staged.count == 1 ? m.staged[0].lastPathComponent : "\(m.staged.count) items") · \(DropFormat.bytes(m.stagedBytes))")
                        .font(.system(size: 11)).foregroundStyle(Ink.tertiary).lineLimit(1).truncationMode(.middle).monospacedDigit()
                }
                HStack(spacing: 6) {
                    Button("AirDrop") { let files = m.staged; m.closeInvite(); Activities.shared.airDrop(files) }.buttonStyle(ChipButtonStyle())
                        .help("Some newer Android phones can receive AirDrop. Set the phone to Everyone for 10 minutes first.")
                    Button("Help") { m.closeInvite(); m.showGuide(.notFound, phone: true) }.buttonStyle(ChipButtonStyle())
                    Button("Cancel") { m.closeInvite() }.buttonStyle(ChipButtonStyle())
                }
                .padding(.top, 2)
            }
            Spacer(minLength: 0)
        }
        .frame(maxHeight: .infinity)
    }
}

