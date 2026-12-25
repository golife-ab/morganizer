import Foundation

public enum SystemProcessSort: String, CaseIterable, Identifiable, Sendable {
    case memory
    case cpu

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .memory: return "Memory"
        case .cpu: return "CPU"
        }
    }
}

public struct SystemProcessRawRecord: Equatable, Sendable {
    public var pid: Int32
    public var name: String
    public var residentBytes: UInt64
    public var cpuTimeTicks: UInt64
    public var bundleIdentifier: String?

    public init(
        pid: Int32,
        name: String,
        residentBytes: UInt64,
        cpuTimeTicks: UInt64,
        bundleIdentifier: String? = nil
    ) {
        self.pid = pid
        self.name = name
        self.residentBytes = residentBytes
        self.cpuTimeTicks = cpuTimeTicks
        self.bundleIdentifier = bundleIdentifier
    }
}

public struct SystemProcessSample: Equatable, Identifiable, Sendable {
    public var pid: Int32
    public var name: String
    public var residentBytes: UInt64
    public var cpuPercent: Double
    public var cpuReady: Bool
    public var bundleIdentifier: String?
    public var isProtected: Bool

    public var id: Int32 { pid }

    public init(
        pid: Int32,
        name: String,
        residentBytes: UInt64,
        cpuPercent: Double,
        cpuReady: Bool,
        bundleIdentifier: String? = nil,
        isProtected: Bool
    ) {
        self.pid = pid
        self.name = name
        self.residentBytes = residentBytes
        self.cpuPercent = max(0, cpuPercent)
        self.cpuReady = cpuReady
        self.bundleIdentifier = bundleIdentifier
        self.isProtected = isProtected
    }

    public var memoryText: String {
        SystemProcessFormatting.memory(residentBytes)
    }

    public var cpuText: String {
        cpuReady ? SystemProcessFormatting.cpu(cpuPercent) : "—"
    }
}

public enum SystemProcessCPUMath {
    public static func nanoseconds(ticks: UInt64, numer: UInt32, denom: UInt32) -> UInt64 {
        guard denom > 0 else { return ticks }
        return ticks.multipliedReportingOverflow(by: UInt64(numer)).partialValue / UInt64(denom)
    }

    /// Instantaneous CPU use. 100% is one fully busy core and may exceed 100% on multiple cores.
    public static func percent(
        previousTicks: UInt64,
        currentTicks: UInt64,
        elapsedNanoseconds: UInt64,
        numer: UInt32,
        denom: UInt32
    ) -> Double {
        guard elapsedNanoseconds > 0 else { return 0 }
        let deltaTicks = currentTicks >= previousTicks ? currentTicks - previousTicks : 0
        let cpuNanoseconds = nanoseconds(ticks: deltaTicks, numer: numer, denom: denom)
        return (Double(cpuNanoseconds) / Double(elapsedNanoseconds)) * 100
    }
}

public enum SystemProcessFormatting {
    public static func memory(_ bytes: UInt64) -> String {
        let gigabyte = 1_073_741_824.0
        let megabyte = 1_048_576.0
        if Double(bytes) >= gigabyte {
            return String(format: "%.1f GB", Double(bytes) / gigabyte)
        }
        let megabytes = Double(bytes) / megabyte
        if megabytes >= 10 {
            return "\(Int(megabytes.rounded())) MB"
        }
        if bytes == 0 {
            return "0 MB"
        }
        return String(format: "%.1f MB", megabytes)
    }

    public static func cpu(_ percent: Double) -> String {
        "\(Int(max(0, percent).rounded()))%"
    }
}

public enum SystemProcessListing {
    public static let defaultLimit = 8

    public static func samples(
        records: [SystemProcessRawRecord],
        previousTicks: [Int32: UInt64],
        elapsedNanoseconds: UInt64,
        timebaseNumer: UInt32,
        timebaseDenom: UInt32,
        selfPID: Int32
    ) -> [SystemProcessSample] {
        records.compactMap { record in
            let name = record.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard record.pid > 0, !name.isEmpty else { return nil }
            let previous = previousTicks[record.pid]
            let ready = previous != nil && elapsedNanoseconds > 0
            let cpu = ready
                ? SystemProcessCPUMath.percent(
                    previousTicks: previous ?? 0,
                    currentTicks: record.cpuTimeTicks,
                    elapsedNanoseconds: elapsedNanoseconds,
                    numer: timebaseNumer,
                    denom: timebaseDenom
                )
                : 0
            return SystemProcessSample(
                pid: record.pid,
                name: name,
                residentBytes: record.residentBytes,
                cpuPercent: cpu,
                cpuReady: ready,
                bundleIdentifier: record.bundleIdentifier,
                isProtected: SystemProcessProtection.isProtected(
                    pid: record.pid,
                    name: name,
                    selfPID: selfPID
                )
            )
        }
    }

    public static func ranked(
        _ samples: [SystemProcessSample],
        by sort: SystemProcessSort,
        limit: Int = defaultLimit
    ) -> [SystemProcessSample] {
        let sorted = samples.sorted { lhs, rhs in
            switch sort {
            case .memory:
                if lhs.residentBytes != rhs.residentBytes {
                    return lhs.residentBytes > rhs.residentBytes
                }
            case .cpu:
                if lhs.cpuPercent != rhs.cpuPercent {
                    return lhs.cpuPercent > rhs.cpuPercent
                }
                if lhs.residentBytes != rhs.residentBytes {
                    return lhs.residentBytes > rhs.residentBytes
                }
            }
            let nameOrder = lhs.name.localizedCaseInsensitiveCompare(rhs.name)
            if nameOrder != .orderedSame {
                return nameOrder == .orderedAscending
            }
            return lhs.pid < rhs.pid
        }
        guard limit > 0 else { return [] }
        return Array(sorted.prefix(limit))
    }
}

public enum SystemProcessProtection {
    public static let protectedNames: Set<String> = [
        "kernel_task",
        "launchd",
        "windowserver",
        "loginwindow",
        "sysmond",
        "watchdogd",
        "configd",
        "notifyd",
        "opendirectoryd",
        "securityd",
        "coreservicesd",
        "launchservicesd",
        "distnoted",
        "cfprefsd",
        "usereventagent",
        "logd",
        "morganizer"
    ]

    public static func isProtected(pid: Int32, name: String, selfPID: Int32) -> Bool {
        if pid <= 1 { return true }
        if pid == selfPID { return true }
        let normalized = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if protectedNames.contains(normalized) { return true }
        if normalized.hasPrefix("morganizer") { return true }
        return false
    }
}

public enum SystemProcessTermination: Equatable, Sendable {
    case quit
    case forceQuit
}
