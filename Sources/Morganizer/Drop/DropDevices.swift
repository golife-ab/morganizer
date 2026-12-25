import AppKit
import SwiftUI
import Observation
import CoreBluetooth
import Network
import IOBluetooth
import QuickLookThumbnailing


// MARK: - Devices

struct DropDevice: Identifiable, Equatable {
    let id: String
    var name: String
    var cdpType: Int?
    var lanAddress: String?
    var lanPort: UInt16 = CDP.tcpPort
    var beaconAddress: String?
    var pairedAddress: String?
    /// Set for a device found through Quick Share, which has none of the above.
    var phone: Phone?
    var seenOnLAN = Date.distantPast
    var seenOnBluetooth = Date.distantPast

    struct Phone: Equatable { var endpoint: NWEndpoint, kind: QuickShareAdvert.Kind }

    static func key(_ name: String) -> String { "pc:" + name.lowercased().trimmingCharacters(in: .whitespaces) }

    init(id: String, name: String) { self.id = id; self.name = name }

    /// Phones pick a new ID each time they show themselves, so two with the
    /// same name stay apart.
    init(phone id: String, name: String, kind: QuickShareAdvert.Kind, endpoint: NWEndpoint) {
        self.init(id: "phone:" + id, name: name)
        phone = Phone(endpoint: endpoint, kind: kind)
    }

    var isPhone: Bool { phone != nil }
    /// What the device is remembered by.
    var memoryKey: String { isPhone ? "phone:" + name.lowercased() : id }

    var nearbyMethods: [DropMethod] {
        if isPhone { return [.quickShare] }
        var m: [DropMethod] = []
        if lanAddress != nil { m.append(.wifi) }
        if beaconAddress != nil { m.append(.bluetooth) }
        return m
    }
    var methods: [DropMethod] { nearbyMethods + (pairedAddress != nil ? [.bluetoothPush] : []) }

    /// What the device said it is. Only CDP self-reports a type; a paired
    /// Bluetooth computer could be anything.
    var kind: String {
        if let phone { return phone.kind.label }
        if let t = cdpType { return DropDeviceInfo.describe(type: t).label }
        return "Paired computer"
    }
    var symbol: String { phone?.kind.symbol ?? cdpType.map { DropDeviceInfo.describe(type: $0).symbol } ?? "desktopcomputer" }
    var fast: Bool { lanAddress != nil || isPhone }
}

struct RememberedDevice: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var cdpType: Int?
    var lastMethod: DropMethod
    var lastUsed: Date
    var fingerprint: String?
    /// Last network address the PC answered on; probed directly next time.
    var lastIP: String?
    /// Set for phones and tablets reached through Quick Share.
    var phoneKind: QuickShareAdvert.Kind?

    var isPhone: Bool { phoneKind != nil }
    var symbol: String { phoneKind?.symbol ?? cdpType.map { DropDeviceInfo.describe(type: $0).symbol } ?? "desktopcomputer" }
    var kind: String? { phoneKind?.label ?? cdpType.map { DropDeviceInfo.describe(type: $0).label } }
}

struct DropHistoryItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var date: Date
    var device: String
    var method: DropMethod
    var files: [String]
    var bytes: UInt64
    var seconds: Double
    var outcome: String
    var detail: String?
}

