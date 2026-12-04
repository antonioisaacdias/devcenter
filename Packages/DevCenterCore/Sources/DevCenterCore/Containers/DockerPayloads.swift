/// Wire format of `GET /containers/json`.
struct ContainerSummaryPayload: Decodable {
    struct PortPayload: Decodable {
        let privatePort: Int
        let publicPort: Int?
        let type: String

        enum CodingKeys: String, CodingKey {
            case privatePort = "PrivatePort"
            case publicPort = "PublicPort"
            case type = "Type"
        }
    }

    let id: String
    let names: [String]
    let image: String
    let state: String
    let status: String
    let ports: [PortPayload]

    enum CodingKeys: String, CodingKey {
        case id = "Id"
        case names = "Names"
        case image = "Image"
        case state = "State"
        case status = "Status"
        case ports = "Ports"
    }

    func toContainer() -> Container {
        let rawName = names.first ?? id
        let name = rawName.hasPrefix("/") ? String(rawName.dropFirst()) : rawName
        let containerPorts = Self.uniquePorts(ports)
        return Container(
            id: id,
            name: name,
            image: image,
            state: ContainerState(rawValue: state) ?? .unknown,
            statusText: status,
            ports: containerPorts
        )
    }

    /// Docker lists IPv4 and IPv6 bindings separately; the row only needs each mapping once.
    private static func uniquePorts(_ ports: [PortPayload]) -> [ContainerPort] {
        var seen = Set<ContainerPort>()
        var result: [ContainerPort] = []
        for port in ports {
            let mapped = ContainerPort(privatePort: port.privatePort, publicPort: port.publicPort, protocolName: port.type)
            if seen.insert(mapped).inserted {
                result.append(mapped)
            }
        }
        return result
    }
}

/// Wire format of `GET /containers/{id}/stats?stream=false&one-shot=true`.
struct ContainerStatsPayload: Decodable {
    struct CPUStats: Decodable {
        struct CPUUsagePayload: Decodable {
            let totalUsage: UInt64
            let perCPUUsage: [UInt64]?

            enum CodingKeys: String, CodingKey {
                case totalUsage = "total_usage"
                case perCPUUsage = "percpu_usage"
            }
        }

        let cpuUsage: CPUUsagePayload
        let systemCPUUsage: UInt64?
        let onlineCPUs: Int?

        enum CodingKeys: String, CodingKey {
            case cpuUsage = "cpu_usage"
            case systemCPUUsage = "system_cpu_usage"
            case onlineCPUs = "online_cpus"
        }
    }

    struct MemoryStats: Decodable {
        struct Details: Decodable {
            let inactiveFile: UInt64?

            enum CodingKeys: String, CodingKey {
                case inactiveFile = "inactive_file"
            }
        }

        let usage: UInt64?
        let limit: UInt64?
        let stats: Details?
    }

    let cpuStats: CPUStats
    let memoryStats: MemoryStats

    enum CodingKeys: String, CodingKey {
        case cpuStats = "cpu_stats"
        case memoryStats = "memory_stats"
    }

    func toStats() -> ContainerStats {
        ContainerStats(
            cpu: ContainerCPUCounters(
                containerTotal: cpuStats.cpuUsage.totalUsage,
                systemTotal: cpuStats.systemCPUUsage ?? 0,
                onlineCPUs: onlineCPUCount()
            ),
            memoryUsageBytes: memoryStats.usage ?? 0,
            inactiveFileBytes: memoryStats.stats?.inactiveFile ?? 0,
            memoryLimitBytes: memoryStats.limit ?? 0
        )
    }

    /// `online_cpus` can be missing or zero on old daemons; fall back to the per-CPU list, then 1.
    private func onlineCPUCount() -> Int {
        if let online = cpuStats.onlineCPUs, online > 0 {
            return online
        }
        if let perCPU = cpuStats.cpuUsage.perCPUUsage, !perCPU.isEmpty {
            return perCPU.count
        }
        return 1
    }
}

/// Error body Docker returns with 4xx/5xx.
struct DockerErrorPayload: Decodable {
    let message: String
}
