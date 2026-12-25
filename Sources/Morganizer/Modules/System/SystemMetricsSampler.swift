import Darwin
import Foundation

public protocol SystemMetricsSampling: AnyObject {
    func sample() -> SystemMetricsSnapshot
}

/// Live CPU, RAM, and root-volume disk readings via Darwin and Foundation APIs.
public final class DarwinSystemMetricsSampler: SystemMetricsSampling {
    private var previousCPUTicks: [SystemCPUTickSample] = []

    public init() {}

    public func sample() -> SystemMetricsSnapshot {
        let cpu = sampleCPU()
        let memory = sampleMemory()
        let disk = sampleDisk()
        return SystemMetricsSnapshot(
            cpuFraction: cpu.fraction,
            memoryFraction: memory.fraction,
            diskFraction: disk.fraction,
            memoryUsedBytes: memory.usedBytes,
            memoryTotalBytes: memory.totalBytes,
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

    private func sampleMemory() -> (fraction: Double, usedBytes: UInt64, totalBytes: UInt64) {
        let totalBytes = ProcessInfo.processInfo.physicalMemory
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride
        )
        let status = withUnsafeMutablePointer(to: &stats) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, rebound, &count)
            }
        }
        guard status == KERN_SUCCESS else {
            return (0, 0, totalBytes)
        }
        let pageSize = UInt64(vm_kernel_page_size)
        let used = SystemMemoryMath.usedBytes(
            internalPages: UInt64(stats.internal_page_count),
            purgeablePages: UInt64(stats.purgeable_count),
            wiredPages: UInt64(stats.wire_count),
            compressorPages: UInt64(stats.compressor_page_count),
            pageSize: pageSize
        )
        return (SystemMemoryMath.usedFraction(usedBytes: used, totalBytes: totalBytes), used, totalBytes)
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
