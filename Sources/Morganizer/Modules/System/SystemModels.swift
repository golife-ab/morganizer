import Foundation

public struct SystemCPUTickSample: Equatable, Sendable {
    public var user: UInt32
    public var system: UInt32
    public var idle: UInt32
    public var nice: UInt32

    public init(user: UInt32, system: UInt32, idle: UInt32, nice: UInt32) {
        self.user = user
        self.system = system
        self.idle = idle
        self.nice = nice
    }
}

public struct SystemMetricsSnapshot: Equatable, Sendable {
    public var cpuFraction: Double
    public var memoryFraction: Double
    public var diskFraction: Double
    public var memoryUsedBytes: UInt64
    public var memoryTotalBytes: UInt64
    public var diskUsedBytes: UInt64
    public var diskTotalBytes: UInt64
    public var processorCount: Int
    public var cpuReady: Bool

    public init(
        cpuFraction: Double,
        memoryFraction: Double,
        diskFraction: Double,
        memoryUsedBytes: UInt64,
        memoryTotalBytes: UInt64,
        diskUsedBytes: UInt64,
        diskTotalBytes: UInt64,
        processorCount: Int,
        cpuReady: Bool
    ) {
        self.cpuFraction = cpuFraction.clamped01
        self.memoryFraction = memoryFraction.clamped01
        self.diskFraction = diskFraction.clamped01
        self.memoryUsedBytes = memoryUsedBytes
        self.memoryTotalBytes = memoryTotalBytes
        self.diskUsedBytes = diskUsedBytes
        self.diskTotalBytes = diskTotalBytes
        self.processorCount = processorCount
        self.cpuReady = cpuReady
    }

    public static let idle = SystemMetricsSnapshot(
        cpuFraction: 0,
        memoryFraction: 0,
        diskFraction: 0,
        memoryUsedBytes: 0,
        memoryTotalBytes: 0,
        diskUsedBytes: 0,
        diskTotalBytes: 0,
        processorCount: 0,
        cpuReady: false
    )

    public var cpuPercent: Int { SystemMetricsFormatting.percent(cpuFraction) }
    public var memoryPercent: Int { SystemMetricsFormatting.percent(memoryFraction) }
    public var diskPercent: Int { SystemMetricsFormatting.percent(diskFraction) }
}

public enum SystemCPUMath {
    public static func usage(previous: [SystemCPUTickSample], current: [SystemCPUTickSample]) -> Double {
        guard previous.count == current.count, !current.isEmpty else { return 0 }
        var used: UInt64 = 0
        var total: UInt64 = 0
        for index in current.indices {
            let user = delta(current[index].user, previous[index].user)
            let system = delta(current[index].system, previous[index].system)
            let idle = delta(current[index].idle, previous[index].idle)
            let nice = delta(current[index].nice, previous[index].nice)
            used += user + system + nice
            total += user + system + nice + idle
        }
        guard total > 0 else { return 0 }
        return min(1, Double(used) / Double(total))
    }

    private static func delta(_ current: UInt32, _ previous: UInt32) -> UInt64 {
        UInt64(current &- previous)
    }
}

public enum SystemMemoryMath {
    public static func usedBytes(
        internalPages: UInt64,
        purgeablePages: UInt64,
        wiredPages: UInt64,
        compressorPages: UInt64,
        pageSize: UInt64
    ) -> UInt64 {
        // App memory excludes purgeable pages and file-backed cache.
        let appPages = internalPages - min(internalPages, purgeablePages)
        return (appPages + wiredPages + compressorPages) * pageSize
    }

    public static func usedFraction(usedBytes: UInt64, totalBytes: UInt64) -> Double {
        guard totalBytes > 0 else { return 0 }
        return min(1, Double(usedBytes) / Double(totalBytes))
    }
}

public enum SystemDiskMath {
    public static func usedBytes(availableBytes: Int64, totalBytes: Int64) -> UInt64 {
        guard totalBytes > 0 else { return 0 }
        let available = max(0, min(availableBytes, totalBytes))
        return UInt64(totalBytes - available)
    }

    public static func usedFraction(availableBytes: Int64, totalBytes: Int64) -> Double {
        guard totalBytes > 0 else { return 0 }
        return min(1, Double(usedBytes(availableBytes: availableBytes, totalBytes: totalBytes)) / Double(totalBytes))
    }
}

public enum SystemMetricsFormatting {
    public static func percent(_ fraction: Double) -> Int {
        Int((fraction.clamped01 * 100).rounded())
    }

    public static func gigabytes(_ bytes: UInt64) -> String {
        let value = Double(bytes) / 1_073_741_824
        return String(format: "%.1f GB", value)
    }

    public static func compactStatus(
        preventSleepEnabled: Bool,
        keyboardCleaningActive: Bool,
        keyboardCleaningRemainingSeconds: Int
    ) -> String? {
        var parts: [String] = []
        if preventSleepEnabled {
            parts.append("Awake")
        }
        if keyboardCleaningActive {
            parts.append("Keys \(max(0, keyboardCleaningRemainingSeconds))s")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

private extension Double {
    var clamped01: Double {
        min(1, max(0, self))
    }
}
