import AppKit
import SwiftUI
import UniformTypeIdentifiers


// MARK: - Settings

struct DropPane: View {
    @AppStorage("dropEnabled") private var enabled = true
    @AppStorage("dropAutoDiscover") private var autoDiscover = true
    @AppStorage("dropPreference") private var preference = DropPreference.automatic.rawValue
    @AppStorage("dropBluetoothPush") private var push = true
    @AppStorage("dropLink") private var linkOn = true
    @AppStorage("dropLinkMinutes") private var minutes = 15
    @AppStorage("dropNotify") private var notify = true
    @AppStorage("dropSendAhead") private var ahead = false
    @AppStorage("dropKeepHistory") private var keepHistory = true

    var body: some View {
        let m = DropModel.shared
        Form {
            Section { PaneHeader(pane: .drop, detail: "Send files to Windows PCs and Android phones with the sharing they already have: Nearby sharing and Quick Share. Nothing to install on the other device.") }
            Section {
                Toggle("Morganizer Drop", isOn: $enabled)
                Toggle("Look for devices automatically", isOn: $autoDiscover).disabled(!enabled)
                Picker("Connect using", selection: $preference) {
                    ForEach(DropPreference.allCases) { Text($0.title).tag($0.rawValue) }
                }.disabled(!enabled)
                Toggle("Show when a send finishes", isOn: $notify).disabled(!enabled)
            } footer: {
                Text("Morganizer looks only while the Drop tab is open or files are being dragged. Automatic uses your network first and Bluetooth only when a PC can't be reached over it. Android phones always use your network.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            DropSetupSection()
            if P.testCopy {
                Section("Speed test") {
                    Toggle("Try sending ahead", isOn: $ahead)
                    Text("Only in this test copy. After a send, the history below shows how fast the PC asked for data.").font(.caption).foregroundStyle(.secondary)
                }
            }
            Section("Other ways to send") {
                Toggle(isOn: $push) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Bluetooth file transfer to paired PCs")
                        Text("Slow (Bluetooth speed). The PC must open “Receive files” first.").font(.caption).foregroundStyle(.secondary)
                    }
                }.disabled(!enabled)
                Toggle(isOn: $linkOn) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Download links")
                        Text("For any PC or phone on the same network. Opens in a browser.").font(.caption).foregroundStyle(.secondary)
                    }
                }.disabled(!enabled)
                Picker("Links expire after", selection: $minutes) {
                    Text("5 minutes").tag(5); Text("15 minutes").tag(15); Text("1 hour").tag(60)
                }.disabled(!enabled || !linkOn)
            }
            Section {
                if m.remembered.isEmpty { Text("Devices you send to appear here.").foregroundStyle(.secondary) }
                ForEach(m.remembered) { r in
                    LabeledContent {
                        HStack(spacing: 10) {
                            Text(r.lastUsed, format: .relative(presentation: .named)).foregroundStyle(.secondary)
                            Button("Forget") { m.forget(r.id) }.buttonStyle(.borderless)
                        }
                    } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(r.name)
                                Text([r.kind, r.lastMethod.title, r.fingerprint.map { "ID \($0.prefix(11))" }].compactMap { $0 }.joined(separator: " · "))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        } icon: { Image(systemName: r.symbol) }
                    }
                }
                if !m.remembered.isEmpty { Button("Forget All Devices…", role: .destructive) { m.forgetAll() } }
            } header: { Text("Remembered devices") }
            Section {
                Toggle("Keep transfer history", isOn: $keepHistory)
                if m.history.isEmpty { Text("Nothing sent yet.").foregroundStyle(.secondary) }
                ForEach(m.history.prefix(12)) { h in
                    LabeledContent {
                        Text(h.date, format: .dateTime.day().month().hour().minute()).foregroundStyle(.secondary).monospacedDigit()
                    } label: {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("\(h.files.count == 1 ? h.files[0] : "\(h.files.count) files") → \(h.device)").lineLimit(1)
                            Text([h.outcome, DropFormat.bytes(h.bytes), h.method.title, h.seconds > 0.5 && h.outcome == "Sent" ? DropFormat.speed(Double(h.bytes) / h.seconds) : nil, h.detail]
                                .compactMap { $0 }.joined(separator: " · ")).font(.caption).foregroundStyle(h.outcome == "Sent" ? Color.secondary : Color.orange).lineLimit(2)
                        }
                    }
                }
                if !m.history.isEmpty { Button("Clear History…", role: .destructive) { m.clearHistory() } }
            } header: { Text("History") }
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Nearby sharing and Quick Share are end-to-end encrypted. Files go straight to the other device; nothing is uploaded anywhere.", systemImage: "lock.fill")
                    Label("Morganizer makes a fresh device certificate each launch, so PCs can't track this Mac. It remembers each PC's ID to notice if it changes.", systemImage: "person.badge.shield.checkmark")
                    Label("Each code for a phone works for one send. When a phone asks before accepting, check that its PIN matches the one here.", systemImage: "qrcode")
                    Label("Download links work only on your network, expire on their own and serve just the files you chose. They aren't encrypted on the network.", systemImage: "link")
                    Label("No analytics. History stays on this Mac.", systemImage: "hand.raised.fill")
                }
                .font(.callout).foregroundStyle(.secondary)
            } header: { Text("Privacy & security") }
        }
        .formStyle(.grouped)
    }
}
