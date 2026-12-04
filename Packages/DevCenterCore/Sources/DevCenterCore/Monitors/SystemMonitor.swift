import Observation

/// Observable system metrics for the UI. Fast metrics run all the time so the charts are
/// already full when the popover opens; detailed metrics run only while it is visible.
@Observable
@MainActor
public final class SystemMonitor {
    public private(set) var cpu: CPUUsage?
    public private(set) var memory: MemoryUsage?
    public private(set) var network: NetworkSnapshot?
    public private(set) var topProcesses: TopProcesses?
    public private(set) var systemInfo: SystemInfo?

    /// Each history holds up to `History.length` samples, oldest first.
    public private(set) var cpuHistory: [Double] = []
    public private(set) var downloadHistory: [Double] = []
    public private(set) var uploadHistory: [Double] = []

    /// Color state of the menu bar icon under the user's thresholds.
    public func alertLevel(for thresholds: AlertThresholds) -> SystemAlertLevel {
        SystemAlertLevel.level(cpuHistory: cpuHistory, pressure: memory?.pressure, thresholds: thresholds)
    }

    private let sampler: SystemSampler
    @ObservationIgnored private var plan: PollingPlan
    @ObservationIgnored private var isDetailedPollingEnabled = false
    @ObservationIgnored private var liveTask: Task<Void, Never>?
    @ObservationIgnored private var processesTask: Task<Void, Never>?
    @ObservationIgnored private var systemInfoTask: Task<Void, Never>?

    public init(sampler: SystemSampler, plan: PollingPlan) {
        self.sampler = sampler
        self.plan = plan
    }

    /// Starts the always-on live metrics loop.
    public func start() {
        guard liveTask == nil else {
            return
        }
        liveTask = repeatingTask(every: plan.liveMetrics) { [weak self] in
            await self?.refreshLiveMetrics()
        }
    }

    /// Turns the popover-only loops on or off.
    public func setDetailedPolling(_ isEnabled: Bool) {
        isDetailedPollingEnabled = isEnabled
        if isEnabled {
            startDetailedTasks()
        } else {
            stopDetailedTasks()
        }
    }

    public func setPollingPlan(_ newPlan: PollingPlan) {
        guard newPlan != plan else {
            return
        }
        plan = newPlan
        liveTask?.cancel()
        liveTask = nil
        start()
        if isDetailedPollingEnabled {
            stopDetailedTasks()
            startDetailedTasks()
        }
    }

    func apply(_ metrics: LiveMetrics) {
        cpu = metrics.cpu
        memory = metrics.memory
        network = metrics.network
        if let cpu = metrics.cpu {
            cpuHistory.append(cpu.totalPercent, keepingLast: History.length)
        }
        if let rate = metrics.network?.rate {
            downloadHistory.append(rate.downloadBytesPerSecond, keepingLast: History.length)
            uploadHistory.append(rate.uploadBytesPerSecond, keepingLast: History.length)
        }
    }

    private func refreshLiveMetrics() async {
        apply(await sampler.sampleLiveMetrics())
    }

    private func refreshTopProcesses() async {
        topProcesses = await sampler.sampleTopProcesses()
    }

    private func refreshSystemInfo() async {
        systemInfo = await sampler.sampleSystemInfo()
    }

    private func startDetailedTasks() {
        if processesTask == nil {
            processesTask = repeatingTask(every: plan.topProcesses) { [weak self] in
                await self?.refreshTopProcesses()
            }
        }
        if systemInfoTask == nil {
            systemInfoTask = repeatingTask(every: plan.systemInfo) { [weak self] in
                await self?.refreshSystemInfo()
            }
        }
    }

    private func stopDetailedTasks() {
        processesTask?.cancel()
        processesTask = nil
        systemInfoTask?.cancel()
        systemInfoTask = nil
    }
}
