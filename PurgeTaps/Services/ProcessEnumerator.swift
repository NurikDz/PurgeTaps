import AppKit
import Darwin
import Foundation

struct RunningProcessSnapshot: Identifiable {
    var id: pid_t { pid }

    let pid: pid_t
    let name: String
    let path: String
    let uid: uid_t?
    /// Approximate % of one CPU core over the sample window (may exceed 100% for multi-threaded work).
    let cpuPercent: Double
    let residentMemoryBytes: UInt64
    let icon: NSImage?
}

enum ProcessEnumerator {
    private static let pidPathBufferSize = 4 * 1024
    private static let procPidTaskInfo: Int32 = 4
    /// `struct proc_taskinfo` from the macOS SDK (see `proc_info.h`).
    private static let procTaskInfoByteCount: Int32 = 96

    /// Offsets into `struct proc_taskinfo` (see `sys/proc_info.h`).
    private enum ProcTaskInfoOffsets {
        static let resident = 8
        /// Existing threads only — better for short CPU samples than totals that include exited threads.
        static let threadsUser = 32
        static let threadsSystem = 40
    }

    /// Two `proc_taskinfo` samples with a short wall-clock gap to estimate CPU% (same idea as Activity Monitor / `top`).
    static func snapshotWithMetrics(showAllProcesses: Bool) -> [RunningProcessSnapshot] {
        let pids = listPids(showAllProcesses: showAllProcesses)
        guard !pids.isEmpty else { return [] }

        let sample0 = taskSamples(for: pids)
        let wallStart = Date().timeIntervalSince1970
        Thread.sleep(forTimeInterval: 0.2)
        let sample1 = taskSamples(for: pids)
        let wallEnd = Date().timeIntervalSince1970
        let wallNs = max((wallEnd - wallStart) * 1_000_000_000, 1)

        var rows: [RunningProcessSnapshot] = []
        rows.reserveCapacity(pids.count)

        for pid in pids {
            let path = pidPath(pid: pid) ?? ""
            let name = processName(pid: pid, fallbackPath: path)
            let uid = fileOwnerUid(path: path)

            let rss: UInt64
            let cpu: Double
            if let a = sample0[pid], let b = sample1[pid] {
                let delta = b.cpuTicks >= a.cpuTicks ? (b.cpuTicks - a.cpuTicks) : 0
                rss = b.resident
                cpu = 100.0 * Double(delta) / Double(wallNs)
            } else {
                rss = 0
                cpu = 0
            }

            rows.append(
                RunningProcessSnapshot(
                    pid: pid,
                    name: name,
                    path: path,
                    uid: uid,
                    cpuPercent: cpu,
                    residentMemoryBytes: rss,
                    icon: nil
                )
            )
        }

        return rows.sorted { lhs, rhs in
            let order = lhs.name.localizedCaseInsensitiveCompare(rhs.name)
            if order == .orderedSame {
                return lhs.pid < rhs.pid
            }
            return order == .orderedAscending
        }
    }

    private static func listPids(showAllProcesses: Bool) -> [pid_t] {
        let byteCount = proc_listallpids(nil, 0)
        guard byteCount > 0 else { return [] }

        var buffer = [pid_t](repeating: 0, count: Int(byteCount) / MemoryLayout<pid_t>.size + 32)
        let written = proc_listallpids(&buffer, Int32(buffer.count * MemoryLayout<pid_t>.size))
        guard written > 0 else { return [] }

        let pidCount = Int(written) / MemoryLayout<pid_t>.size
        let myUid = getuid()
        var pids: [pid_t] = []
        pids.reserveCapacity(pidCount)

        for i in 0..<pidCount {
            let pid = buffer[i]
            guard pid > 0 else { continue }

            let path = pidPath(pid: pid) ?? ""
            let uid = fileOwnerUid(path: path)

            if !showAllProcesses {
                guard let uid, uid == myUid else { continue }
            }
            pids.append(pid)
        }
        return pids
    }

    private struct TaskSample {
        let cpuTicks: UInt64
        let resident: UInt64
    }

    private static func taskSamples(for pids: [pid_t]) -> [pid_t: TaskSample] {
        var out: [pid_t: TaskSample] = [:]
        out.reserveCapacity(pids.count)
        for pid in pids {
            guard let sample = readTaskSample(pid: pid) else { continue }
            out[pid] = sample
        }
        return out
    }

    private static func readTaskSample(pid: pid_t) -> TaskSample? {
        var storage = [UInt8](repeating: 0, count: Int(procTaskInfoByteCount))
        let rc = storage.withUnsafeMutableBytes { raw in
            proc_pidinfo(pid, procPidTaskInfo, 0, raw.baseAddress!, procTaskInfoByteCount)
        }
        guard rc == procTaskInfoByteCount else { return nil }
        return storage.withUnsafeBytes { raw in
            let rss = raw.load(fromByteOffset: ProcTaskInfoOffsets.resident, as: UInt64.self)
            let tu = raw.load(fromByteOffset: ProcTaskInfoOffsets.threadsUser, as: UInt64.self)
            let ts = raw.load(fromByteOffset: ProcTaskInfoOffsets.threadsSystem, as: UInt64.self)
            return TaskSample(cpuTicks: tu &+ ts, resident: rss)
        }
    }

    private static func pidPath(pid: pid_t) -> String? {
        let max = pidPathBufferSize
        let buffer = UnsafeMutablePointer<CChar>.allocate(capacity: max)
        defer { buffer.deallocate() }
        let rc = proc_pidpath(pid, buffer, UInt32(max))
        guard rc > 0 else { return nil }
        return String(cString: buffer)
    }

    private static func processName(pid: pid_t, fallbackPath: String) -> String {
        let max = Int(MAXCOMLEN)
        let buffer = UnsafeMutablePointer<CChar>.allocate(capacity: max)
        defer { buffer.deallocate() }
        let rc = proc_name(pid, buffer, UInt32(max))
        if rc > 0 {
            return String(cString: buffer)
        }
        if !fallbackPath.isEmpty {
            return URL(fileURLWithPath: fallbackPath).lastPathComponent
        }
        return "pid-\(pid)"
    }

    private static func fileOwnerUid(path: String) -> uid_t? {
        guard !path.isEmpty else { return nil }
        let attrs = try? FileManager.default.attributesOfItem(atPath: path)
        guard let number = attrs?[.ownerAccountID] as? NSNumber else { return nil }
        return uid_t(truncatingIfNeeded: number.uint64Value)
    }

}
