import AppKit
import Darwin
import Foundation

public protocol SystemProcessSampling: AnyObject {
    func sample() -> [SystemProcessSample]
}

/// Live process memory and CPU via Darwin `libproc` and AppKit running-application names.
public final class DarwinSystemProcessSampler: SystemProcessSampling {
    private var previousTicks: [Int32: UInt64] = [:]
    private var previousSampleAt: UInt64?
    private let selfPID: Int32
    private let timebase: mach_timebase_info_data_t

    public init(selfPID: Int32 = ProcessInfo.processInfo.processIdentifier) {
        self.selfPID = selfPID
        var info = mach_timebase_info_data_t()
        mach_timebase_info(&info)
        timebase = info
    }

    public func sample() -> [SystemProcessSample] {
        let now = clock_gettime_nsec_np(CLOCK_MONOTONIC)
        let elapsed = previousSampleAt.map { now >= $0 ? now - $0 : 0 } ?? 0
        let records = readRecords()
        let samples = SystemProcessListing.samples(
            records: records,
            previousTicks: previousTicks,
            elapsedNanoseconds: elapsed,
            timebaseNumer: timebase.numer,
            timebaseDenom: timebase.denom,
            selfPID: selfPID
        )
        previousTicks = Dictionary(uniqueKeysWithValues: records.map { ($0.pid, $0.cpuTimeTicks) })
        previousSampleAt = now
        return samples
    }

    private func readRecords() -> [SystemProcessRawRecord] {
        let estimated = proc_listallpids(nil, 0)
        guard estimated > 0 else { return [] }
        var pids = [pid_t](repeating: 0, count: Int(estimated) + 32)
        let byteCount = Int32(pids.count * MemoryLayout<pid_t>.stride)
        let listed = pids.withUnsafeMutableBufferPointer { buffer in
            proc_listallpids(buffer.baseAddress, byteCount)
        }
        guard listed > 0 else { return [] }

        var records: [SystemProcessRawRecord] = []
        records.reserveCapacity(Int(listed))
        for pid in pids.prefix(Int(listed)) where pid > 0 {
            guard let record = readRecord(pid: pid) else { continue }
            records.append(record)
        }
        return records
    }

    private func readRecord(pid: pid_t) -> SystemProcessRawRecord? {
        var info = proc_taskinfo()
        let filled = proc_pidinfo(
            pid,
            PROC_PIDTASKINFO,
            0,
            &info,
            Int32(MemoryLayout<proc_taskinfo>.size)
        )
        guard filled == Int32(MemoryLayout<proc_taskinfo>.size) else { return nil }

        let running = NSRunningApplication(processIdentifier: pid)
        let name = resolvedName(pid: pid, running: running)
        guard !name.isEmpty else { return nil }
        return SystemProcessRawRecord(
            pid: pid,
            name: name,
            residentBytes: info.pti_resident_size,
            cpuTimeTicks: info.pti_total_user &+ info.pti_total_system,
            bundleIdentifier: running?.bundleIdentifier
        )
    }

    private func resolvedName(pid: pid_t, running: NSRunningApplication?) -> String {
        if let localized = running?.localizedName?.trimmingCharacters(in: .whitespacesAndNewlines),
           !localized.isEmpty {
            return localized
        }
        var buffer = [CChar](repeating: 0, count: 256)
        let length = buffer.withUnsafeMutableBufferPointer { pointer in
            proc_name(pid, pointer.baseAddress, UInt32(pointer.count))
        }
        guard length > 0 else { return "" }
        return String(cString: buffer)
    }
}
