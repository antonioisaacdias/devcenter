import Foundation

/// Metrics refreshed every base interval, also while the popover is closed.
struct LiveMetrics: Sendable, Equatable {
    let cpu: CPUUsage?
    let memory: MemoryUsage?
    let network: NetworkSnapshot?
}

/// Slow-changing machine information.
public struct SystemInfo: Sendable, Equatable {
    public let disk: DiskUsage?
    public let battery: BatteryStatus?
    public let cpuTemperatureCelsius: Double?
    public let load: LoadAverage?
    public let bootDate: Date?
}

/// Owns every system sampler and runs them off the main actor.
/// The stateful samplers never leave this actor.
public actor SystemSampler {
    /// Metrics that can fail independently; each failure is logged once per kind.
    private enum Metric: String {
        case cpu
        case memory
        case network
        case topProcesses
        case disk
        case temperature
        case load
        case bootDate
    }

    private let cpuSampler = CPUSampler()
    private let memorySampler = MemorySampler()
    private let networkSampler = NetworkSampler()
    private let processSampler = ProcessSampler()
    private let diskSampler = DiskSampler()
    private let batterySampler = BatterySampler()
    private let thermalSampler = ThermalSampler()
    private let loadSampler = LoadSampler()
    private var reportedFailures: Set<String> = []
    private var hasCompletedFirstLiveSample = false

    public init() {}

    func sampleLiveMetrics() -> LiveMetrics {
        let metrics = LiveMetrics(
            cpu: cpuSampler.sample(),
            memory: memorySampler.sample(),
            network: networkSampler.sample()
        )
        // The first CPU reading is always nil (no previous ticks), so it is not a failure.
        if hasCompletedFirstLiveSample {
            reportIfMissing(metrics.cpu, .cpu)
        }
        hasCompletedFirstLiveSample = true
        reportIfMissing(metrics.memory, .memory)
        reportIfMissing(metrics.network, .network)
        return metrics
    }

    func sampleTopProcesses() async -> TopProcesses? {
        let processes = await processSampler.sample()
        reportIfMissing(processes, .topProcesses)
        return processes
    }

    /// Battery is not reported: `nil` is normal on desktops.
    func sampleSystemInfo() -> SystemInfo {
        let info = SystemInfo(
            disk: diskSampler.sample(),
            battery: batterySampler.sample(),
            cpuTemperatureCelsius: thermalSampler.sample(),
            load: loadSampler.sampleLoad(),
            bootDate: loadSampler.sampleBootDate()
        )
        reportIfMissing(info.disk, .disk)
        reportIfMissing(info.cpuTemperatureCelsius, .temperature)
        reportIfMissing(info.load, .load)
        reportIfMissing(info.bootDate, .bootDate)
        return info
    }

    private func reportIfMissing<Value>(_ value: Value?, _ metric: Metric) {
        guard value == nil, reportedFailures.insert(metric.rawValue).inserted else {
            return
        }
        Log.system.error("Could not read \(metric.rawValue, privacy: .public); showing it as unavailable")
    }
}
