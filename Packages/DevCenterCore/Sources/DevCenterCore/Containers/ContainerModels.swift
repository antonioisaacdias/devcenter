/// A Colima virtual machine profile.
public struct ColimaProfile: Sendable, Hashable, Identifiable {
    public var id: String { name }
    public let name: String
    public let isRunning: Bool
    public let cpuCount: Int
    public let memoryBytes: UInt64
    public let diskBytes: UInt64
    /// Container runtime inside the VM, e.g. "docker" or "containerd".
    public let runtime: String

    public var usesDocker: Bool {
        runtime == "docker"
    }

    public init(name: String, isRunning: Bool, cpuCount: Int, memoryBytes: UInt64, diskBytes: UInt64, runtime: String) {
        self.name = name
        self.isRunning = isRunning
        self.cpuCount = cpuCount
        self.memoryBytes = memoryBytes
        self.diskBytes = diskBytes
        self.runtime = runtime
    }
}

/// Docker container state as reported by the Engine API.
public enum ContainerState: String, Sendable, Hashable {
    case created
    case running
    case paused
    case restarting
    case removing
    case exited
    case dead
    case unknown
}

public enum ContainerAction: String, Sendable, Hashable, CaseIterable {
    case start
    case stop
    case restart

    /// Actions that make sense for a container in `state`.
    public static func available(for state: ContainerState) -> [ContainerAction] {
        switch state {
        case .running, .restarting:
            return [.stop, .restart]
        case .created, .exited, .dead:
            return [.start]
        case .paused, .removing, .unknown:
            return []
        }
    }
}

public struct ContainerPort: Sendable, Hashable {
    public let privatePort: Int
    public let publicPort: Int?
    /// "tcp" or "udp".
    public let protocolName: String

    public init(privatePort: Int, publicPort: Int?, protocolName: String) {
        self.privatePort = privatePort
        self.publicPort = publicPort
        self.protocolName = protocolName
    }
}

public struct Container: Sendable, Hashable, Identifiable {
    public let id: String
    public let name: String
    public let image: String
    public let state: ContainerState
    /// Human text from Docker, e.g. "Up 3 weeks".
    public let statusText: String
    public let ports: [ContainerPort]

    /// Ports bound on the host, the ones worth showing and opening.
    public var publishedPorts: [ContainerPort] {
        ports.filter { $0.publicPort != nil }
    }

    public init(id: String, name: String, image: String, state: ContainerState, statusText: String, ports: [ContainerPort]) {
        self.id = id
        self.name = name
        self.image = image
        self.state = state
        self.statusText = statusText
        self.ports = ports
    }
}

/// Cumulative CPU counters of a container, in nanoseconds.
public struct ContainerCPUCounters: Sendable, Equatable {
    public let containerTotal: UInt64
    public let systemTotal: UInt64
    public let onlineCPUs: Int

    public init(containerTotal: UInt64, systemTotal: UInt64, onlineCPUs: Int) {
        self.containerTotal = containerTotal
        self.systemTotal = systemTotal
        self.onlineCPUs = onlineCPUs
    }
}

/// One reading of `/containers/{id}/stats`.
public struct ContainerStats: Sendable, Equatable {
    public let cpu: ContainerCPUCounters
    public let memoryUsageBytes: UInt64
    public let inactiveFileBytes: UInt64
    public let memoryLimitBytes: UInt64

    public init(cpu: ContainerCPUCounters, memoryUsageBytes: UInt64, inactiveFileBytes: UInt64, memoryLimitBytes: UInt64) {
        self.cpu = cpu
        self.memoryUsageBytes = memoryUsageBytes
        self.inactiveFileBytes = inactiveFileBytes
        self.memoryLimitBytes = memoryLimitBytes
    }
}

/// Usage shown in a container row.
public struct ContainerUsage: Sendable, Equatable {
    /// 0–100 per CPU times online CPUs (Docker CLI semantics). `nil` until two readings exist.
    public let cpuPercent: Double?
    public let memoryUsedBytes: UInt64
    public let memoryLimitBytes: UInt64

    public init(cpuPercent: Double?, memoryUsedBytes: UInt64, memoryLimitBytes: UInt64) {
        self.cpuPercent = cpuPercent
        self.memoryUsedBytes = memoryUsedBytes
        self.memoryLimitBytes = memoryLimitBytes
    }

    public init(stats: ContainerStats, previousCPU: ContainerCPUCounters?) {
        self.init(
            cpuPercent: Self.cpuPercent(previous: previousCPU, current: stats.cpu),
            memoryUsedBytes: Self.memoryUsed(stats),
            memoryLimitBytes: stats.memoryLimitBytes
        )
    }

    /// Docker CLI formula: `(containerDelta / systemDelta) * onlineCPUs * 100`.
    /// Returns `nil` for the first reading or when counters went down (container restarted).
    public static func cpuPercent(previous: ContainerCPUCounters?, current: ContainerCPUCounters) -> Double? {
        guard let previous else {
            return nil
        }
        guard current.containerTotal >= previous.containerTotal, current.systemTotal > previous.systemTotal else {
            return nil
        }
        let containerDelta = Double(current.containerTotal - previous.containerTotal)
        let systemDelta = Double(current.systemTotal - previous.systemTotal)
        return containerDelta / systemDelta * Double(current.onlineCPUs) * 100
    }

    /// Docker CLI formula for cgroup v2: usage minus inactive page cache.
    public static func memoryUsed(_ stats: ContainerStats) -> UInt64 {
        guard stats.memoryUsageBytes > stats.inactiveFileBytes else {
            return 0
        }
        return stats.memoryUsageBytes - stats.inactiveFileBytes
    }
}
