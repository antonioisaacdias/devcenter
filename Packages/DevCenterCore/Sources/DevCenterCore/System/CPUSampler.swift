import Darwin

/// Raw tick counters of one CPU core. Counters are 32-bit and may wrap.
struct CPUTicks: Sendable, Equatable {
    public var user: UInt32
    public var system: UInt32
    public var idle: UInt32
    public var nice: UInt32

    init(user: UInt32, system: UInt32, idle: UInt32, nice: UInt32) {
        self.user = user
        self.system = system
        self.idle = idle
        self.nice = nice
    }
}

/// CPU usage between two tick readings.
public struct CPUUsage: Sendable, Equatable {
    /// Usage of the whole CPU, 0–100.
    public let totalPercent: Double
    /// Usage of each core, each 0–100.
    public let perCorePercent: [Double]

    init(totalPercent: Double, perCorePercent: [Double]) {
        self.totalPercent = totalPercent
        self.perCorePercent = perCorePercent
    }

    /// Returns `nil` when the two readings cannot be compared (first reading or core count changed).
    static func usage(from previous: [CPUTicks], to current: [CPUTicks]) -> CPUUsage? {
        guard !current.isEmpty, previous.count == current.count else {
            return nil
        }
        let deltas = zip(previous, current).map { TickDelta(from: $0, to: $1) }
        let perCore = deltas.map(\.busyPercent)
        let busy = deltas.reduce(0) { $0 + $1.busy }
        let total = deltas.reduce(0) { $0 + $1.total }
        let totalPercent = TickDelta.percent(busy: busy, total: total)
        return CPUUsage(totalPercent: totalPercent, perCorePercent: perCore)
    }
}

/// Tick difference of one core. Uses wrapping subtraction because the kernel counters are 32-bit.
private struct TickDelta {
    let busy: Double
    let total: Double

    init(from previous: CPUTicks, to current: CPUTicks) {
        let user = Double(current.user &- previous.user)
        let system = Double(current.system &- previous.system)
        let nice = Double(current.nice &- previous.nice)
        let idle = Double(current.idle &- previous.idle)
        busy = user + system + nice
        total = busy + idle
    }

    var busyPercent: Double {
        TickDelta.percent(busy: busy, total: total)
    }

    private static let percentScale = 100.0

    static func percent(busy: Double, total: Double) -> Double {
        guard total > 0 else {
            return 0
        }
        return min(percentScale, busy / total * percentScale)
    }
}

/// Reads per-core ticks from the kernel and keeps the previous reading to compute usage.
final class CPUSampler {
    private let host = mach_host_self()
    private var previousTicks: [CPUTicks] = []

    /// The first call returns `nil` because there is no previous reading yet.
    func sample() -> CPUUsage? {
        guard let currentTicks = readTicks() else {
            return nil
        }
        defer {
            previousTicks = currentTicks
        }
        return CPUUsage.usage(from: previousTicks, to: currentTicks)
    }

    private func readTicks() -> [CPUTicks]? {
        var coreCount: natural_t = 0
        var info: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0
        let result = host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &coreCount, &info, &infoCount)
        guard result == KERN_SUCCESS, let info else {
            return nil
        }
        defer {
            // The kernel allocates this array in our address space; without this it leaks every call.
            let byteCount = vm_size_t(Int(infoCount) * MemoryLayout<integer_t>.stride)
            vm_deallocate(mach_task_self_, vm_address_t(UInt(bitPattern: info)), byteCount)
        }
        let statesPerCore = Int(CPU_STATE_MAX)
        return (0..<Int(coreCount)).map { core in
            let offset = core * statesPerCore
            return CPUTicks(
                user: UInt32(bitPattern: info[offset + Int(CPU_STATE_USER)]),
                system: UInt32(bitPattern: info[offset + Int(CPU_STATE_SYSTEM)]),
                idle: UInt32(bitPattern: info[offset + Int(CPU_STATE_IDLE)]),
                nice: UInt32(bitPattern: info[offset + Int(CPU_STATE_NICE)])
            )
        }
    }
}
