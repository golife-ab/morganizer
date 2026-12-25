import Foundation
import Network
import Darwin
import CommonCrypto


// MARK: - Local network helpers

enum DropNetwork {
    struct Interface { let name: String; let address: String; let broadcast: String? }

    static func interfaces() -> [Interface] {
        var result: [Interface] = []
        var ifap: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifap) == 0, let first = ifap else { return [] }
        defer { freeifaddrs(ifap) }
        var cursor: UnsafeMutablePointer<ifaddrs>? = first
        while let ifa = cursor?.pointee {
            defer { cursor = ifa.ifa_next }
            let flags = Int32(ifa.ifa_flags)
            guard let addr = ifa.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET),
                  flags & IFF_UP != 0, flags & IFF_LOOPBACK == 0 else { continue }
            let name = String(cString: ifa.ifa_name)
            guard !name.hasPrefix("utun"), !name.hasPrefix("awdl"), !name.hasPrefix("llw"), !name.hasPrefix("bridge") else { continue }
            let ip = string(addr)
            var bcast: String?
            if flags & IFF_BROADCAST != 0, let b = ifa.ifa_dstaddr { bcast = string(b) }
            if let ip { result.append(Interface(name: name, address: ip, broadcast: bcast)) }
        }
        return result.sorted { rank($0.name) < rank($1.name) }
    }

    private static func rank(_ name: String) -> Int { name == "en0" ? 0 : name.hasPrefix("en") ? 1 : 2 }

    private static func string(_ sa: UnsafeMutablePointer<sockaddr>) -> String? {
        var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
        guard getnameinfo(sa, socklen_t(sa.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 else { return nil }
        return String(cString: host)
    }

    static func primaryIPv4() -> String? { interfaces().first?.address }
}

