import AppKit
import SwiftUI
import UniformTypeIdentifiers


// MARK: - Devices

struct DevicePicker: View {
    var armed: Bool
    var body: some View {
        let m = DropModel.shared
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(armed ? "Send to" : "Drop files here to send them to a PC or phone")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(armed ? Ink.secondary : Ink.primary)
                Spacer(minLength: 4)
                Button { m.showGuide(.setup) } label: { Image(systemName: "questionmark").font(.system(size: 10, weight: .bold)).foregroundStyle(Ink.secondary) }
                    .buttonStyle(IconButtonStyle(size: 22)).help("How to set up the other device").accessibilityLabel("How to set up the other device")
                if m.discovering {
                    ProgressView().controlSize(.mini).scaleEffect(0.8).frame(width: 14, height: 14)
                } else {
                    Button { m.beginDiscovery(); DispatchQueue.main.asyncAfter(deadline: .now() + 20) { m.endDiscovery() } } label: {
                        Image(systemName: "arrow.clockwise").font(.system(size: 9.5, weight: .bold))
                    }.buttonStyle(IconButtonStyle(size: 20)).help("Look for devices")
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 10) {
                    if m.linkIsBest { LinkTile(armed: armed, best: true) }
                    ForEach(m.devices) { d in DeviceTile(device: d, armed: armed).transition(.scale(scale: 0.6).combined(with: .opacity)) }
                    ForEach(m.absentRemembered.prefix(m.devices.isEmpty ? 2 : 1)) { r in GhostTile(device: r, armed: armed) }
                    PhoneTile(armed: armed)
                    if P.dropLink && !m.linkIsBest { LinkTile(armed: armed) }
                    if m.devices.isEmpty { SearchHint().padding(.leading, 4) }
                }
                .padding(.vertical, 2)
            }
            if let err = m.lastError {
                Text(err).font(.system(size: 11)).foregroundStyle(Ink.alarm).lineLimit(1)
            }
        }
    }
}

struct SearchHint: View {
    var body: some View {
        let m = DropModel.shared
        VStack(alignment: .leading, spacing: 3) {
            Text(m.searchingLong ? "Nothing found yet" : "Looking for devices…").font(.system(size: 12, weight: .semibold))
            Text(m.networkNote ?? m.bluetoothNote ?? (m.searchingLong ? "For a phone, choose Android phone. A PC's Wi-Fi is usually set to Public." : "Windows PCs need two settings first. Android phones just scan a code."))
                .font(.system(size: 11)).foregroundStyle(Ink.tertiary).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                Button("Show Me How") { m.showGuide(m.searchingLong ? .notFound : .setup) }.buttonStyle(ChipButtonStyle())
                if m.bluetoothNote != nil && m.canAskForBluetooth {
                    Button(IslandModel.shared.compact ? "Bluetooth" : "Allow Bluetooth") { m.requestBluetooth() }.buttonStyle(ChipButtonStyle())
                }
            }
            .padding(.top, 3)
        }
        .frame(width: 236, height: 84, alignment: .leading)
    }
}

struct DeviceTile: View {
    let device: DropDevice
    var armed: Bool
    var body: some View {
        let m = DropModel.shared
        let busy = m.transfers.contains { $0.active && $0.device.id == device.id }
        let method = m.plan(for: device, forced: nil).first
        Button { m.send(to: device) } label: {
            VStack(spacing: 4) {
                ZStack(alignment: .bottomTrailing) {
                    Image(systemName: device.symbol).font(.system(size: 19, weight: .medium))
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(busy ? Ink.drop.opacity(0.28) : Ink.fill))
                    if let method {
                        Image(systemName: method.symbol).font(.system(size: 7.5, weight: .bold)).foregroundStyle(.black)
                            .frame(width: 16, height: 16).background(Circle().fill(method.fast ? Ink.drop : Color.white.opacity(0.85)))
                            .offset(x: 3, y: 2)
                    }
                }
                Text(device.name).font(.system(size: 11, weight: .medium)).lineLimit(1).truncationMode(.middle).minimumScaleFactor(0.85).frame(height: 14)
                Text(method?.short ?? "Unavailable").font(.system(size: 10)).foregroundStyle(method?.fast == true ? Ink.drop : Ink.tertiary).lineLimit(1)
            }
            .frame(width: 92, height: 80, alignment: .top)
            .opacity(armed && method != nil ? 1 : 0.7)
        }
        .buttonStyle(HoverLiftStyle())
        .disabled(!armed || method == nil || busy)
        .help("\(device.name) · \(device.kind)\(m.isRemembered(device) ? " · sent before" : "") · \(device.methods.map(\.title).joined(separator: ", "))")
        .contextMenu {
            Text(device.kind)
            ForEach(device.methods) { mtd in
                Button("Send via \(mtd.title)") { m.send(to: device, method: mtd) }.disabled(!armed)
            }
            if m.isRemembered(device) { Divider(); Button(device.isPhone ? "Forget This Phone" : "Forget This PC") { m.forget(device.memoryKey) } }
        }
        .accessibilityLabel("Send to \(device.name), \(device.kind), \(method?.title ?? "unavailable")")
    }
}

/// A device sent to before that isn't around right now. A phone never is until
/// it scans, so its tile goes straight to the code.
struct GhostTile: View {
    let device: RememberedDevice
    var armed: Bool
    private var scans: Bool { device.isPhone && armed }
    var body: some View {
        Button {
            let m = DropModel.shared
            if scans { m.invitePhone() } else { m.showGuide(.notFound, phone: device.isPhone) }
        } label: { tile }
            .buttonStyle(HoverLiftStyle())
            .help(scans ? "Show a code for \(device.name) to scan." : "\(device.name) isn't nearby. Click for what to check.")
            .accessibilityLabel(scans ? "\(device.name). Shows a code to scan." : "\(device.name), not nearby. Shows what to check.")
    }
    private var tile: some View {
        VStack(spacing: 4) {
            Image(systemName: device.symbol).font(.system(size: 19, weight: .medium))
                .foregroundStyle(Ink.tertiary).frame(width: 44, height: 44)
                .background(Circle().strokeBorder(Ink.hairline, style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
            Text(device.name).font(.system(size: 11, weight: .medium)).foregroundStyle(Ink.tertiary).lineLimit(1).truncationMode(.middle).minimumScaleFactor(0.85).frame(height: 14)
            Text(scans ? "Scan to send" : "Not nearby").font(.system(size: 10)).foregroundStyle(Ink.tertiary)
        }
        .frame(width: 92, height: 80, alignment: .top)
    }
}

/// Shows the code a phone scans to receive the files.
struct PhoneTile: View {
    var armed: Bool
    var body: some View {
        Button { DropModel.shared.invitePhone() } label: {
            VStack(spacing: 4) {
                Image(systemName: "smartphone").font(.system(size: 19, weight: .medium)).frame(width: 44, height: 44)
                    .background(Circle().fill(Ink.fill))
                Text("Android phone").font(.system(size: 11, weight: .medium)).lineLimit(1).minimumScaleFactor(0.85).frame(height: 14)
                Text("Scan to send").font(.system(size: 10)).foregroundStyle(Ink.tertiary)
            }
            .frame(width: 92, height: 80, alignment: .top)
            .opacity(armed ? 1 : 0.7)
        }
        .buttonStyle(HoverLiftStyle())
        .disabled(!armed)
        .help("Show a code to scan with the phone's camera. Uses Android's own Quick Share, nothing to install.")
        .accessibilityLabel("Send to an Android phone. Shows a code to scan.")
    }
}

struct LinkTile: View {
    var armed: Bool
    var best = false
    var body: some View {
        Button { DropModel.shared.shareLink() } label: {
            VStack(spacing: 4) {
                Image(systemName: "qrcode").font(.system(size: 18, weight: .medium)).frame(width: 44, height: 44)
                    .foregroundStyle(best ? Ink.drop : Color.primary).background(Circle().fill(best ? Ink.drop.opacity(0.18) : Ink.fill))
                Text("Link").font(.system(size: 11, weight: .medium)).frame(height: 14)
                Text(best ? "Fastest" : "Any browser").font(.system(size: 10, weight: best ? .semibold : .regular)).foregroundStyle(best ? Ink.drop : Ink.tertiary)
            }
            .frame(width: 92, height: 80, alignment: .top)
            .opacity(armed ? 1 : 0.7)
        }
        .buttonStyle(HoverLiftStyle())
        .disabled(!armed)
        .help(best ? "Usually the quickest way for big files. Open the link in any browser on the other device, on the same network." : "Make a download link for a device on this network. Works in any browser, nothing to install.")
    }
}

