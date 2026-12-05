import Darwin

/// Memory pressure as reported by the kernel (`kern.memorystatus_vm_pressure_level`).
public enum MemoryPressure: Sendable, Equatable {
    case normal
    case warning
    case critical

    /// Maps the kernel level (1, 2, 4) to a case; any other value is `nil`.
    init?(kernelLevel: Int32) {
        switch kernelLevel {
        case 1:
            self = .normal
        case 2:
            self = .warning
        case 4:
            self = .critical
        default:
            return nil
        }
    }
}

/// Snapshot of physical memory use, in bytes.
public struct MemoryUsage: Sendable, Equatable {
    public let totalBytes: UInt64
    /// App + wired + compressed, the same definition Activity Monitor uses for "Memory Used".
    public let usedBytes: UInt64
    public let appBytes: UInt64
    public let wiredBytes: UInt64
    public let compressedBytes: UInt64
    public let swapUsedBytes: UInt64
    public let pressure: MemoryPressure?

    /// Memory not used by apps, wired or compressed pages (includes file cache).
    public var freeBytes: UInt64 {
        guard totalBytes > usedBytes else {
            return 0
        }
        return totalBytes - usedBytes
    }

    /// Share of total memory that `bytes` represents, 0–1.
    public func fraction(of bytes: UInt64) -> Double {
        guard totalBytes > 0 else {
            return 0
        }
        return Double(bytes) / Double(totalBytes)
    }

    init(
        totalBytes: UInt64,
        appBytes: UInt64,
        wiredBytes: UInt64,
        compressedBytes: UInt64,
        swapUsedBytes: UInt64,
        pressure: MemoryPressure?
    ) {
        self.totalBytes = totalBytes
        self.appBytes = appBytes
        self.wiredBytes = wiredBytes
        self.compressedBytes = compressedBytes
        self.swapUsedBytes = swapUsedBytes
        self.pressure = pressure
        self.usedBytes = appBytes + wiredBytes + compressedBytes
    }

    /// Builds usage from kernel page counts. App memory is internal pages minus purgeable pages.
    static func fromPages(
        pageSize: UInt64,
        internalPages: UInt64,
        purgeablePages: UInt64,
        wiredPages: UInt64,
        compressedPages: UInt64,
        totalBytes: UInt64,
        swapUsedBytes: UInt64,
        pressure: MemoryPressure?
    ) -> MemoryUsage {
        let appPages = internalPages > purgeablePages ? internalPages - purgeablePages : 0
        return MemoryUsage(
            totalBytes: totalBytes,
            appBytes: appPages * pageSize,
            wiredBytes: wiredPages * pageSize,
            compressedBytes: compressedPages * pageSize,
            swapUsedBytes: swapUsedBytes,
            pressure: pressure
        )
    }
}

/// Reads memory statistics from the kernel.
struct MemorySampler {
    private let host = mach_host_self()

    func sample() -> MemoryUsage? {
        guard let statistics = readStatistics() else {
            return nil
        }
        guard let totalBytes = Sysctl.value(named: "hw.memsize", as: UInt64.self) else {
            return nil
        }
        let swap = Sysctl.value(named: "vm.swapusage", as: xsw_usage.self)
        let pressureLevel = Sysctl.value(named: "kern.memorystatus_vm_pressure_level", as: Int32.self)
        let pressure = pressureLevel.flatMap { MemoryPressure(kernelLevel: $0) }
        return MemoryUsage.fromPages(
            pageSize: UInt64(sysconf(_SC_PAGESIZE)),
            internalPages: UInt64(statistics.internal_page_count),
            purgeablePages: UInt64(statistics.purgeable_count),
            wiredPages: UInt64(statistics.wire_count),
            compressedPages: UInt64(statistics.compressor_page_count),
            totalBytes: totalBytes,
            swapUsedBytes: swap.map { UInt64($0.xsu_used) } ?? 0,
            pressure: pressure
        )
    }

    private func readStatistics() -> vm_statistics64? {
        var statistics = vm_statistics64()
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride
        )
        let result = withUnsafeMutablePointer(to: &statistics) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { reboundPointer in
                host_statistics64(host, HOST_VM_INFO64, reboundPointer, &count)
            }
        }
        guard result == KERN_SUCCESS else {
            return nil
        }
        return statistics
    }
}
