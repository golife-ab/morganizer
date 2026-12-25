import AppKit
import SwiftUI
import Observation
import CoreBluetooth
import Network
import IOBluetooth
import QuickLookThumbnailing


// MARK: - Transfers

@MainActor @Observable
final class DropTransfer: Identifiable {
    enum Phase: Equatable {
        case preparing, connecting, waiting, sending, done, declined, cancelled, failed(String)
        var finished: Bool { [.done, .declined, .cancelled].contains(self) || { if case .failed = self { return true }; return false }() }
    }

    let id = UUID()
    let device: DropDevice
    let urls: [URL]
    var names: [String]
    var method: DropMethod
    let forcedMethod: DropMethod?
    var phase: Phase = .preparing
    var totalBytes: UInt64 = 0
    var bytes: UInt64 = 0
    var speed: Double = 0
    var note: String?
    /// The same four digits show on the phone when it asks to accept.
    var pin: String?
    /// Set when a send fails for a reason the person can fix on the other device.
    var trouble: DropTrouble?
    /// The other device has been asked for a while without an answer.
    var waitingLong = false
    /// Sending, with over a minute to go: a link would likely be quicker.
    var slowGoing = false
    var thumbnail: NSImage?
    var started = Date()
    var sendingSince: Date?
    @ObservationIgnored var waitingSince: Date?
    var finishedAt: Date?
    @ObservationIgnored var task: Task<Void, Never>?
    @ObservationIgnored var cancelAction: (() -> Void)?
    @ObservationIgnored let counter = ProgressCounter()
    @ObservationIgnored var lastSample: (Date, UInt64)?

    init(device: DropDevice, urls: [URL], method: DropMethod, forced: DropMethod?) {
        self.device = device; self.urls = urls; self.method = method; self.forcedMethod = forced
        names = urls.map(\.lastPathComponent)
    }

    var progress: Double { totalBytes == 0 ? (phase == .done ? 1 : 0) : min(1, Double(bytes) / Double(totalBytes)) }
    var eta: Double? {
        guard phase == .sending, speed > 1, totalBytes > bytes else { return nil }
        return Double(totalBytes - bytes) / speed
    }
    var title: String { names.count == 1 ? names[0] : "\(names[0]) and \(names.count - 1) more" }
    var active: Bool { !phase.finished }
}

/// Bytes sent, written from the transfer queue and sampled on the main thread.
final class ProgressCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var value: UInt64 = 0
    func set(_ v: UInt64) { lock.lock(); value = v; lock.unlock() }
    func get() -> UInt64 { lock.lock(); defer { lock.unlock() }; return value }
}

struct DropLinkState {
    var url: URL
    var qr: NSImage?
    var expires: Date
    var names: [String]
    var bytes: UInt64
    var downloads = 0
    var served: UInt64 = 0
}

/// A code on show for a phone to scan. Good for one send.
struct DropPhoneInvite {
    let invite: QuickShareInvite
    let qr: NSImage?
}

