import Darwin
import Foundation
import IOKit

/// Samples system-wide CPU and memory metrics using `host_statistics64` and `sysctl`.
public final class SystemMetricsSampler: @unchecked Sendable {
    private var previousTicks: (user: UInt64, system: UInt64, idle: UInt64, nice: UInt64)?
    public let chipName: String
    public let coreCount: Int
    public let totalMemoryBytes: UInt64

    public init() {
        self.coreCount = max(1, ProcessInfo.processInfo.activeProcessorCount)
        self.totalMemoryBytes = ProcessInfo.processInfo.physicalMemory
        self.chipName = Self.readChipName()
    }

    public func sample() -> SystemMetricsSnapshot {
        let cpu = sampleCPU()
        let mem = sampleMemory()
        let swapUsed = sampleSwapUsedBytes()
        let pressure = sampleMemoryPressureLevel(usedBytes: mem.active + mem.wired + mem.compressed)
        let thermal = sampleThermalLevel()
        let gpu = sampleGPUUtilization()
        return SystemMetricsSnapshot(
            chipName: chipName,
            coreCount: coreCount,
            cpuUserPercent: cpu.user,
            cpuSystemPercent: cpu.system,
            cpuIdlePercent: cpu.idle,
            totalMemoryBytes: totalMemoryBytes,
            activeMemoryBytes: mem.active,
            wiredMemoryBytes: mem.wired,
            compressedMemoryBytes: mem.compressed,
            freeMemoryBytes: mem.free,
            swapUsedBytes: swapUsed,
            memoryPressureLevel: pressure,
            thermalLevel: thermal,
            gpuUtilizationPercent: gpu
        )
    }

    private func sampleCPU() -> (user: Double, system: Double, idle: Double) {
        var cpuLoad = host_cpu_load_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.stride / MemoryLayout<integer_t>.stride)
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }

        let result = withUnsafeMutablePointer(to: &cpuLoad) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else {
            return (0, 0, 100)
        }

        let current = (
            user: UInt64(cpuLoad.cpu_ticks.0),
            system: UInt64(cpuLoad.cpu_ticks.1),
            idle: UInt64(cpuLoad.cpu_ticks.2),
            nice: UInt64(cpuLoad.cpu_ticks.3)
        )

        defer { previousTicks = current }

        guard let prev = previousTicks else {
            return (0, 0, 100)
        }

        let dUser = current.user >= prev.user ? current.user - prev.user : 0
        let dSys = current.system >= prev.system ? current.system - prev.system : 0
        let dIdle = current.idle >= prev.idle ? current.idle - prev.idle : 0
        let dNice = current.nice >= prev.nice ? current.nice - prev.nice : 0
        let total = Double(dUser + dSys + dIdle + dNice)
        guard total > 0 else {
            return (0, 0, 100)
        }

        let userPct = Double(dUser + dNice) / total * 100.0
        let sysPct = Double(dSys) / total * 100.0
        let idlePct = Double(dIdle) / total * 100.0
        return (userPct, sysPct, idlePct)
    }

    private func sampleMemory() -> (active: UInt64, wired: UInt64, compressed: UInt64, free: UInt64) {
        var vmStats = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }

        let result = withUnsafeMutablePointer(to: &vmStats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else {
            return (0, 0, 0, totalMemoryBytes)
        }

        var pageSize: vm_size_t = 16384
        host_page_size(host, &pageSize)
        let ps = UInt64(pageSize)

        let active = UInt64(vmStats.active_count) * ps
        let wired = UInt64(vmStats.wire_count) * ps
        let compressed = UInt64(vmStats.compressor_page_count) * ps
        let used = active + wired + compressed
        let free = totalMemoryBytes > used ? totalMemoryBytes - used : UInt64(vmStats.free_count) * ps
        return (active, wired, compressed, free)
    }

    private static func readChipName() -> String {
        var size = 0
        if sysctlbyname("machdep.cpu.brand_string", nil, &size, nil, 0) == 0, size > 1 {
            var buf = [CChar](repeating: 0, count: size)
            if sysctlbyname("machdep.cpu.brand_string", &buf, &size, nil, 0) == 0 {
                let s = buf.withUnsafeBufferPointer { ptr in
                    guard let base = ptr.baseAddress else { return "" }
                    return String(cString: base).trimmingCharacters(in: .whitespacesAndNewlines)
                }
                if !s.isEmpty { return s }
            }
        }
        return "Apple Silicon"
    }

    private func sampleSwapUsedBytes() -> UInt64 {
        var swap = xsw_usage()
        var size = MemoryLayout<xsw_usage>.stride
        if sysctlbyname("vm.swapusage", &swap, &size, nil, 0) == 0 {
            return swap.xsu_used
        }
        return 0
    }

    private func sampleMemoryPressureLevel(usedBytes: UInt64) -> MemoryPressureLevel {
        var level: Int32 = 0
        var size = MemoryLayout<Int32>.stride
        if sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) == 0 {
            switch level {
            case 4...: return .critical
            case 2, 3: return .warn
            default: return .normal
            }
        }
        let ratio = totalMemoryBytes > 0 ? Double(usedBytes) / Double(totalMemoryBytes) : 0
        if ratio >= 0.88 { return .critical }
        if ratio >= 0.74 { return .warn }
        return .normal
    }

    private func sampleThermalLevel() -> ThermalLevel {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: return .nominal
        case .fair: return .fair
        case .serious: return .serious
        case .critical: return .critical
        @unknown default: return .nominal
        }
    }

    /// Reads Apple Silicon / macOS GPU utilization % via IOKit `IOAccelerator` (zero root required).
    private func sampleGPUUtilization() -> Double? {
        var iterator: io_iterator_t = 0
        guard let matching = IOServiceMatching("IOAccelerator") else { return nil }
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            return nil
        }
        defer { IOObjectRelease(iterator) }

        var maxUtil: Double?
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            var propsRef: Unmanaged<CFMutableDictionary>?
            guard IORegistryEntryCreateCFProperties(service, &propsRef, kCFAllocatorDefault, 0) == KERN_SUCCESS,
                  let props = propsRef?.takeRetainedValue() as? [String: Any],
                  let stats = props["PerformanceStatistics"] as? [String: Any] else {
                continue
            }
            if let util = (stats["Device Utilization %"] as? NSNumber)?.doubleValue ??
                (stats["Renderer Utilization %"] as? NSNumber)?.doubleValue {
                let clamped = min(100, max(0, util))
                if let current = maxUtil {
                    maxUtil = max(current, clamped)
                } else {
                    maxUtil = clamped
                }
            }
        }
        return maxUtil
    }
}
