import Foundation

/// A Colima virtual machine profile.
public struct ColimaProfile: Sendable, Hashable, Identifiable {
    public var id: String { name }
    public let name: String
    public let isRunning: Bool
    public let cpuCount: Int
    public let memoryBytes: UInt64
    /// Container runtime inside the VM, e.g. "docker" or "containerd".
    let runtime: String

    var usesDocker: Bool {
        runtime == "docker"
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
    let protocolName: String

    /// `http://localhost:<host port>` for published TCP ports; `nil` for UDP or unpublished
    /// ports, which a browser cannot open.
    public var localURL: URL? {
        guard protocolName == "tcp", let publicPort else {
            return nil
        }
        return URL(string: "http://localhost:\(publicPort)")
    }
}

public struct Container: Sendable, Hashable, Identifiable {
    public let id: String
    public let name: String
    public let image: String
    public let state: ContainerState
    /// Human text from Docker, e.g. "Up 3 weeks".
    public let statusText: String
    let ports: [ContainerPort]

    /// Ports bound on the host, the ones worth showing.
    public var publishedPorts: [ContainerPort] {
        ports.filter { $0.publicPort != nil }
    }
}

/// Cumulative CPU counters of a container, in nanoseconds.
public struct ContainerCPUCounters: Sendable, Equatable {
    let containerTotal: UInt64
    let systemTotal: UInt64
    let onlineCPUs: Int
}

/// One reading of `/containers/{id}/stats`.
public struct ContainerStats: Sendable, Equatable {
    let cpu: ContainerCPUCounters
    let memoryUsageBytes: UInt64
    let inactiveFileBytes: UInt64
}

/// Usage shown in a container row.
public struct ContainerUsage: Sendable, Equatable {
    private static let percentScale = 100.0

    /// 0–100 per CPU times online CPUs (Docker CLI semantics). `nil` until two readings exist.
    public let cpuPercent: Double?
    public let memoryUsedBytes: UInt64

    init(stats: ContainerStats, previousCPU: ContainerCPUCounters?) {
        cpuPercent = Self.cpuPercent(previous: previousCPU, current: stats.cpu)
        memoryUsedBytes = Self.memoryUsed(stats)
    }

    /// Docker CLI formula: `(containerDelta / systemDelta) * onlineCPUs * 100`.
    /// Returns `nil` for the first reading or when counters went down (container restarted).
    static func cpuPercent(previous: ContainerCPUCounters?, current: ContainerCPUCounters) -> Double? {
        guard let previous else {
            return nil
        }
        guard current.containerTotal >= previous.containerTotal, current.systemTotal > previous.systemTotal else {
            return nil
        }
        let containerDelta = Double(current.containerTotal - previous.containerTotal)
        let systemDelta = Double(current.systemTotal - previous.systemTotal)
        return containerDelta / systemDelta * Double(current.onlineCPUs) * percentScale
    }

    /// Docker CLI formula for cgroup v2: usage minus inactive page cache.
    static func memoryUsed(_ stats: ContainerStats) -> UInt64 {
        guard stats.memoryUsageBytes > stats.inactiveFileBytes else {
            return 0
        }
        return stats.memoryUsageBytes - stats.inactiveFileBytes
    }
}
