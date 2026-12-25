// Settings window, laid out like System Settings: a sidebar of panes, each a
// grouped form.

import AppKit
import SwiftUI
import ServiceManagement


// MARK: Devices

struct DevicesPane: View {
    @AppStorage("bluetoothCards") private var enabled = true
    var body: some View {
        let model = DevicesModel.shared
        Form {
            Section { PaneHeader(pane: .devices, detail: "When AirPods or other Bluetooth devices connect, the island shows them with their battery. Click the battery in the island for all your devices.") }
            Section {
                Toggle("Show devices when they connect", isOn: $enabled).onChange(of: enabled) { _, v in if v { BluetoothEngine.shared.start() } }
            }
            Section("Connected") {
                if model.connected.isEmpty { Text("Nothing connected right now.").foregroundStyle(.secondary) }
                ForEach(model.connected) { d in
                    LabeledContent {
                        Text([d.left.map { "L \($0)%" }, d.right.map { "R \($0)%" }, d.caseLevel.map { "Case \($0)%" }, d.single.map { "\($0)%" }].compactMap { $0 }.joined(separator: "  ·  "))
                            .foregroundStyle(.secondary).monospacedDigit()
                    } label: { Label(d.name, systemImage: d.symbol) }
                }
            }
        }
        .formStyle(.grouped)
    }
}

