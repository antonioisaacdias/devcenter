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
    /// Color state of the menu bar icon. Only assigned when it changes, so the menu bar
    /// label does not re-render on every sample.
    public private(set) var alertLevel = SystemAlertLevel.normal

    /// Each history holds up to `History.length` samples, oldest first.
    public private(set) var cpuHistory: [Double] = []
    public private(set) var downloadHistory: [Double] = []
    public private(set) var uploadHistory: [Double] = []

    private let sampler: SystemSampler
    @ObservationIgnored private var plan: PollingPlan
    @ObservationIgnored private var alertThresholds: AlertThresholds
    @ObservationIgnored private var isDetailedPollingEnabled = false
    @ObservationIgnored private var liveTask: Task<Void, Never>?
    @ObservationIgnored private var processesTask: Task<Void, Never>?
    @ObservationIgnored private var systemInfoTask: Task<Void, Never>?

    public init(sampler: SystemSampler, plan: PollingPlan, alertThresholds: AlertThresholds) {
        self.sampler = sampler
        self.plan = plan
        self.alertThresholds = alertThresholds
    }

    /// Starts the always-on live metrics loop.
    public func start() {
        guard liveTask == nil else {
            return
        }
        liveTask = repeatingTask(every: plan.liveMetrics) { [weak self] in
            guard let self else {
                return false
            }
            await self.refreshLiveMetrics()
            return true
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
        updateAlertLevel()
    }

    public func setAlertThresholds(_ thresholds: AlertThresholds) {
        alertThresholds = thresholds
        updateAlertLevel()
    }

    /// Whether the popover-only loops are running. Exposed for tests.
    var hasDetailedTasks: Bool {
        processesTask != nil && systemInfoTask != nil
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
        updateAlertLevel()
    }

    private func updateAlertLevel() {
        let newLevel = SystemAlertLevel.level(
            cpuHistory: cpuHistory,
            pressure: memory?.pressure,
            thresholds: alertThresholds,
            windowSamples: alertThresholds.windowSamples(sampleInterval: plan.liveMetrics)
        )
        if newLevel != alertLevel {
            alertLevel = newLevel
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
                guard let self else {
                    return false
                }
                await self.refreshTopProcesses()
                return true
            }
        }
        if systemInfoTask == nil {
            systemInfoTask = repeatingTask(every: plan.systemInfo) { [weak self] in
                guard let self else {
                    return false
                }
                await self.refreshSystemInfo()
                return true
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
