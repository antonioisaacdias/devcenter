/// Metrics refreshed every base interval, also while the popover is closed.
public struct LiveMetrics: Sendable, Equatable {
    public let cpu: CPUUsage?
    public let memory: MemoryUsage?
    public let network: NetworkSnapshot?

    public init(cpu: CPUUsage?, memory: MemoryUsage?, network: NetworkSnapshot?) {
        self.cpu = cpu
        self.memory = memory
        self.network = network
    }
}

import Foundation

/// Slow-changing machine information.
public struct SystemInfo: Sendable, Equatable {
    public let disk: DiskUsage?
    public let battery: BatteryStatus?
    public let cpuTemperatureCelsius: Double?
    public let load: LoadAverage?
    public let bootDate: Date?

    public init(
        disk: DiskUsage?,
        battery: BatteryStatus?,
        cpuTemperatureCelsius: Double?,
        load: LoadAverage?,
        bootDate: Date?
    ) {
        self.disk = disk
        self.battery = battery
        self.cpuTemperatureCelsius = cpuTemperatureCelsius
        self.load = load
        self.bootDate = bootDate
    }
}

/// Owns every system sampler and runs them off the main actor.
/// The stateful samplers never leave this actor.
public actor SystemSampler {
    private let cpuSampler = CPUSampler()
    private let memorySampler = MemorySampler()
    private let networkSampler = NetworkSampler()
    private let processSampler = ProcessSampler()
    private let diskSampler = DiskSampler()
    private let batterySampler = BatterySampler()
    private let thermalSampler = ThermalSampler()
    private let loadSampler = LoadSampler()

    public init() {}

    public func sampleLiveMetrics() -> LiveMetrics {
        LiveMetrics(
            cpu: cpuSampler.sample(),
            memory: memorySampler.sample(),
            network: networkSampler.sample()
        )
    }

    public func sampleTopProcesses() async -> TopProcesses? {
        await processSampler.sample()
    }

    public func sampleSystemInfo() -> SystemInfo {
        SystemInfo(
            disk: diskSampler.sample(),
            battery: batterySampler.sample(),
            cpuTemperatureCelsius: thermalSampler.sample(),
            load: loadSampler.sampleLoad(),
            bootDate: loadSampler.sampleBootDate()
        )
    }
}
