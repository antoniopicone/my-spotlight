import Foundation
import Darwin

/// Collects bounded, read-only local macOS system metrics for the AI Dashboard artifact.
/// Measurements never leave the machine and are injected locally AFTER the AI finishes.
public enum SystemMetrics {
    public static func snapshot(focus: String) -> DashboardSnapshotData {
        let wantCPU = focus == "all" || focus == "cpu"
        let wantMem = focus == "all" || focus == "memory"
        let wantStorage = focus == "all" || focus == "storage"
        let wantServices = focus == "all" || focus == "services"

        let cpuPercent = wantCPU ? sampleCPUPercent() : nil
        let cores = ProcessInfo.processInfo.processorCount

        let (memUsed, memTotal): (UInt64?, UInt64?) = wantMem ? sampleMemory() : (nil, nil)

        var filesystems: [DashboardFilesystem] = []
        var folders: [DashboardFolder] = []
        var storagePartial = false
        if wantStorage {
            filesystems = sampleFilesystems()
            let (f, partial) = sampleHomeFolders()
            folders = f
            storagePartial = partial
        }

        var svcTotal: Int? = nil
        var svcRunning: Int? = nil
        var svcFailed: Int? = nil
        var svcPartial = false
        if wantServices {
            let res = ProcessRunner.run(executable: "/bin/launchctl", arguments: ["list"], maxBytes: 256 * 1024, timeout: 2.0)
            if res.exitCode == 0, let text = String(data: res.stdout, encoding: .utf8) {
                var total = 0, running = 0, failed = 0
                for line in text.split(separator: "\n").dropFirst() {
                    let cols = line.split(whereSeparator: \.isWhitespace)
                    guard cols.count >= 3 else { continue }
                    total += 1
                    if cols[0] != "-" { running += 1 }
                    if let code = Int(cols[1]), code != 0 && cols[0] == "-" { failed += 1 }
                }
                svcTotal = total
                svcRunning = running
                svcFailed = failed
                svcPartial = res.truncated
            }
        }

        return DashboardSnapshotData(
            capturedAt: ArtifactValidator.isoTimestamp(),
            cpuPercent: cpuPercent,
            cpuCores: cores,
            memoryUsedBytes: memUsed,
            memoryTotalBytes: memTotal,
            filesystems: filesystems,
            homeFolders: folders,
            storagePartial: storagePartial,
            serviceTotal: svcTotal,
            serviceRunning: svcRunning,
            serviceFailed: svcFailed,
            servicesPartial: svcPartial
        )
    }

    private static func readCPUTicks() -> (user: UInt64, system: UInt64, idle: UInt64, nice: UInt64)? {
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.size / MemoryLayout<integer_t>.size)
        var info = host_cpu_load_info_data_t()
        let kr = withUnsafeMutablePointer(to: &info) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, intPtr, &count)
            }
        }
        guard kr == KERN_SUCCESS else { return nil }
        return (
            UInt64(info.cpu_ticks.0),
            UInt64(info.cpu_ticks.1),
            UInt64(info.cpu_ticks.2),
            UInt64(info.cpu_ticks.3)
        )
    }

    private static func sampleCPUPercent() -> Double? {
        guard let t1 = readCPUTicks() else { return nil }
        Thread.sleep(forTimeInterval: 0.2)
        guard let t2 = readCPUTicks() else { return nil }
        let du = t2.user &- t1.user
        let ds = t2.system &- t1.system
        let di = t2.idle &- t1.idle
        let dn = t2.nice &- t1.nice
        let total = du + ds + di + dn
        guard total > 0 else { return nil }
        return Double(du + ds + dn) / Double(total) * 100.0
    }

    private static func sampleMemory() -> (UInt64?, UInt64?) {
        let total = ProcessInfo.processInfo.physicalMemory
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        var vmStats = vm_statistics64_data_t()
        let kr = withUnsafeMutablePointer(to: &vmStats) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, intPtr, &count)
            }
        }
        guard kr == KERN_SUCCESS else { return (nil, total) }
        var pageSize: vm_size_t = 0
        host_page_size(mach_host_self(), &pageSize)
        let usedPages = UInt64(vmStats.active_count) + UInt64(vmStats.wire_count) + UInt64(vmStats.compressor_page_count)
        let usedBytes = min(total, usedPages * UInt64(pageSize))
        return (usedBytes, total)
    }

    private static func sampleFilesystems() -> [DashboardFilesystem] {
        var out: [DashboardFilesystem] = []
        let mounts = ["/"] + ((try? FileManager.default.contentsOfDirectory(atPath: "/Volumes")) ?? []).map { "/Volumes/\($0)" }
        var seenDevs: Set<Int32> = []
        for path in mounts {
            var st = statfs()
            guard statfs(path, &st) == 0 else { continue }
            let devId = st.f_fsid.val.0
            if !seenDevs.insert(devId).inserted { continue }
            let blockSize = UInt64(st.f_bsize)
            let total = UInt64(st.f_blocks) * blockSize
            let avail = UInt64(st.f_bavail) * blockSize
            guard total > 0 else { continue }
            let used = total >= avail ? total - avail : 0
            out.append(DashboardFilesystem(mountPoint: path, usedBytes: used, totalBytes: total))
        }
        return out
    }

    private static func sampleHomeFolders() -> ([DashboardFolder], Bool) {
        let home = NSHomeDirectory()
        let res = ProcessRunner.run(
            executable: "/usr/bin/du",
            arguments: ["-d", "1", "-k", "-x", home],
            maxBytes: 64 * 1024,
            timeout: 2.5
        )
        let text = String(data: res.stdout, encoding: .utf8) ?? ""
        var folders: [DashboardFolder] = []
        for line in text.split(separator: "\n") {
            let parts = line.split(separator: "\t", maxSplits: 1)
            guard parts.count == 2, let kb = UInt64(parts[0].trimmingCharacters(in: .whitespaces)) else { continue }
            let path = String(parts[1])
            if path == home { continue }
            let name = URL(fileURLWithPath: path).lastPathComponent
            if name.hasPrefix(".") { continue }
            folders.append(DashboardFolder(name: name, bytes: kb * 1024))
        }
        folders.sort { $0.bytes > $1.bytes }
        return (Array(folders.prefix(8)), res.timedOut || res.truncated)
    }
}
