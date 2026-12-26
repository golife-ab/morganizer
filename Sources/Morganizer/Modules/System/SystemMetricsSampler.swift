import Darwin
import Foundation

public protocol SystemMetricsSampling: AnyObject {
    func sample() -> SystemMetricsSnapshot
    func reset()
}

public extension SystemMetricsSampling {
    func reset() {}
}

/// Live CPU, RAM, and root-volume disk readings via Darwin and Foundation APIs.
public final class DarwinSystemMetricsSampler: SystemMetricsSampling {
    private var previousCPUTicks: [SystemCPUTickSample] = []

    public init() {}

    public func reset() {
        previousCPUTicks = []
    }

    public func sample() -> SystemMetricsSnapshot {
        let cpu = sampleCPU()
        let memory = sampleMemoryPressure()
        let disk = sampleDisk()
        return SystemMetricsSnapshot(
            cpuFraction: cpu.fraction,
            memoryFraction: memory,
            diskFraction: disk.fraction,
            diskUsedBytes: disk.usedBytes,
            diskTotalBytes: disk.totalBytes,
            processorCount: cpu.processorCount,
            cpuReady: cpu.ready
        )
    }

    private func sampleCPU() -> (fraction: Double, processorCount: Int, ready: Bool) {
        guard let ticks = readProcessorTicks() else {
            return (0, previousCPUTicks.count, false)
        }
        defer { previousCPUTicks = ticks.samples }
        guard previousCPUTicks.count == ticks.samples.count, !previousCPUTicks.isEmpty else {
            return (0, ticks.samples.count, false)
        }
        return (
            SystemCPUMath.usage(previous: previousCPUTicks, current: ticks.samples),
            ticks.samples.count,
            true
        )
    }

    private func readProcessorTicks() -> (samples: [SystemCPUTickSample], processorCount: Int)? {
        var processorCount: natural_t = 0
        var info: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0
        let status = host_processor_info(
            mach_host_self(),
            PROCESSOR_CPU_LOAD_INFO,
            &processorCount,
            &info,
            &infoCount
        )
        guard status == KERN_SUCCESS, let info else { return nil }
        defer {
            let size = vm_size_t(infoCount) * vm_size_t(MemoryLayout<integer_t>.stride)
            vm_deallocate(mach_task_self_, vm_address_t(UInt(bitPattern: info)), size)
        }

        var samples: [SystemCPUTickSample] = []
        samples.reserveCapacity(Int(processorCount))
        info.withMemoryRebound(to: processor_cpu_load_info.self, capacity: Int(processorCount)) { pointer in
            for index in 0 ..< Int(processorCount) {
                let ticks = pointer[index].cpu_ticks
                samples.append(
                    SystemCPUTickSample(
                        user: UInt32(ticks.0),
                        system: UInt32(ticks.1),
                        idle: UInt32(ticks.2),
                        nice: UInt32(ticks.3)
                    )
                )
            }
        }
        return (samples, Int(processorCount))
    }

    private func sampleMemoryPressure() -> Double? {
        // The same kernel level that memory_pressure -Q reports as system-wide free memory.
        var freePercent: Int32 = 0
        var size = MemoryLayout.size(ofValue: freePercent)
        guard sysctlbyname("kern.memorystatus_level", &freePercent, &size, nil, 0) == 0,
              size == MemoryLayout<Int32>.size else { return nil }
        return SystemMemoryMath.pressureFraction(freePercent: Int(freePercent))
    }

    private func sampleDisk() -> (fraction: Double, usedBytes: UInt64, totalBytes: UInt64) {
        let url = URL(fileURLWithPath: "/")
        let keys: Set<URLResourceKey> = [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey
        ]
        guard let values = try? url.resourceValues(forKeys: keys),
              let total = values.volumeTotalCapacity,
              total > 0
        else {
            return (0, 0, 0)
        }
        let available: Int64
        if let important = values.volumeAvailableCapacityForImportantUsage, important > 0 {
            available = important
        } else if let fallback = values.volumeAvailableCapacity {
            available = Int64(fallback)
        } else {
            available = 0
        }
        let totalBytes = Int64(total)
        let used = SystemDiskMath.usedBytes(availableBytes: available, totalBytes: totalBytes)
        return (
            SystemDiskMath.usedFraction(availableBytes: available, totalBytes: totalBytes),
            used,
            UInt64(total)
        )
    }
}
