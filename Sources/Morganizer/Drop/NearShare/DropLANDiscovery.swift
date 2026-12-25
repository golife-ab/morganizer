import Foundation
import Network
import Darwin
import CommonCrypto


// MARK: - LAN discovery (UDP 5050)

/// Finds PCs with Nearby sharing on the same network by broadcasting CDP
/// presence requests. Windows answers with its name and device type.
final class CDPLANDiscovery: @unchecked Sendable {
    struct Found { let name: String; let type: Int; let address: String }

    private let q = DispatchQueue(label: "app.morganizer.drop.discovery")
    private var fd: Int32 = -1
    private var source: DispatchSourceRead?
    private var timer: DispatchSourceTimer?
    private var startedAt = Date()
    private var unicast: Set<String> = []
    var onFound: ((Found) -> Void)?

    /// PCs seen before. Asked directly as well as by broadcast, because many
    /// routers (mesh Wi-Fi especially) drop broadcasts between wireless devices.
    func setKnownAddresses(_ ips: [String]) {
        let clean = Set(ips.filter { $0.split(separator: ".").count == 4 })
        q.async { self.unicast = clean }
    }
    private(set) var error: String?

    func start() {
        q.async { [self] in
            guard fd < 0 else { return }
            fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
            guard fd >= 0 else { error = "Couldn't open a network socket."; return }
            var on: Int32 = 1
            setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &on, socklen_t(MemoryLayout<Int32>.size))
            setsockopt(fd, SOL_SOCKET, SO_REUSEPORT, &on, socklen_t(MemoryLayout<Int32>.size))
            setsockopt(fd, SOL_SOCKET, SO_BROADCAST, &on, socklen_t(MemoryLayout<Int32>.size))
            _ = fcntl(fd, F_SETFL, fcntl(fd, F_GETFL) | O_NONBLOCK)
            // Windows answers to port 5050; fall back to any port if it's taken.
            if !bind(port: CDP.udpPort) { _ = bind(port: 0) }
            let src = DispatchSource.makeReadSource(fileDescriptor: fd, queue: q)
            src.setEventHandler { [weak self] in self?.read() }
            src.resume()
            source = src
            startedAt = Date()
            let t = DispatchSource.makeTimerSource(queue: q)
            t.schedule(deadline: .now(), repeating: .milliseconds(500))
            t.setEventHandler { [weak self] in self?.tick() }
            t.resume()
            timer = t
        }
    }

    func stop() {
        q.async { [self] in
            timer?.cancel(); timer = nil
            source?.cancel(); source = nil
            if fd >= 0 { close(fd); fd = -1 }
        }
    }

    private func bind(port: UInt16) -> Bool {
        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = port.bigEndian
        addr.sin_addr = in_addr(s_addr: INADDR_ANY)
        return withUnsafePointer(to: &addr) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) == 0 } }
    }

    static let presenceRequest: [UInt8] = {
        var h = CDPHeader(type: .discovery)
        h.sessionID = 0
        return h.encoded(totalLength: h.size + 1) + [0]
    }()

    private func tick() {
        // Every 0.5 s for the first 5 s, then every 2 s.
        if Date().timeIntervalSince(startedAt) > 5, Int(Date().timeIntervalSince1970 * 2) % 4 != 0 { return }
        var targets = Set(DropNetwork.interfaces().compactMap(\.broadcast))
        targets.insert("255.255.255.255")
        targets.formUnion(unicast)
        for t in targets { send(to: t) }
    }

    private func send(to host: String) {
        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = CDP.udpPort.bigEndian
        guard inet_pton(AF_INET, host, &addr.sin_addr) == 1 else { return }
        let packet = CDPLANDiscovery.presenceRequest
        _ = packet.withUnsafeBytes { buf in
            withUnsafePointer(to: &addr) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                sendto(fd, buf.baseAddress, buf.count, 0, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            } }
        }
    }

    private func read() {
        var buf = [UInt8](repeating: 0, count: 2048)
        while true {
            var from = sockaddr_in()
            var len = socklen_t(MemoryLayout<sockaddr_in>.size)
            let n = withUnsafeMutablePointer(to: &from) { p in
                p.withMemoryRebound(to: sockaddr.self, capacity: 1) { recvfrom(fd, &buf, buf.count, 0, $0, &len) }
            }
            guard n > 0 else { return }
            var ipBuf = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
            inet_ntop(AF_INET, &from.sin_addr, &ipBuf, socklen_t(ipBuf.count))
            let ip = String(cString: ipBuf)
            if let found = CDPLANDiscovery.parsePresence(Array(buf[0..<n]), from: ip) { onFound?(found) }
        }
    }

    static func parsePresence(_ packet: [UInt8], from ip: String) -> Found? {
        guard let (h, size) = try? CDPHeader.parse(packet), h.type == .discovery else { return nil }
        var r = WireReader(packet, at: size)
        guard (try? r.u8()) == 1 else { return nil }            // presence response
        guard let _ = try? r.i16(), let type = try? r.i16(), let name = try? r.string() else { return nil }
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters))
        guard !clean.isEmpty else { return nil }
        return Found(name: String(clean.prefix(64)), type: Int(type), address: ip)
    }
}

