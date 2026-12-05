/// Which memory pressure levels color the icon.
public enum MemoryPressureRule: String, Sendable, CaseIterable {
    case ignore
    case criticalOnly
    case warningAndCritical
}

/// User-configurable limits for `SystemAlertLevel`. Out-of-range input (for example from
/// a hand-edited preferences file) is clamped instead of trusted.
public struct AlertThresholds: Sendable, Equatable {
    public static let defaultCPUElevatedPercent = 80
    public static let defaultCPUCriticalPercent = 95
    public static let defaultWindowSeconds = 10
    public static let allowedWindowSeconds = [5, 10, 30, 60]
    public static let defaultMemoryPressureRule = MemoryPressureRule.warningAndCritical
    public static let minimumCPUPercent = 1
    public static let maximumCPUPercent = 100

    /// Average CPU (0–100) over the window that turns the icon orange.
    public let cpuElevatedPercent: Double
    /// Average CPU (0–100) over the window that turns the icon red. Never below `cpuElevatedPercent`.
    public let cpuCriticalPercent: Double
    public let window: Duration
    public let memoryPressureRule: MemoryPressureRule

    public init(
        cpuElevatedPercent: Int,
        cpuCriticalPercent: Int,
        windowSeconds: Int,
        memoryPressureRule: MemoryPressureRule
    ) {
        let elevated = Self.clampedPercent(cpuElevatedPercent)
        let critical = max(Self.clampedPercent(cpuCriticalPercent), elevated)
        let seconds = Self.allowedWindowSeconds.contains(windowSeconds) ? windowSeconds : Self.defaultWindowSeconds
        self.cpuElevatedPercent = Double(elevated)
        self.cpuCriticalPercent = Double(critical)
        self.window = .seconds(seconds)
        self.memoryPressureRule = memoryPressureRule
    }

    /// Samples arrive once per `sampleInterval`; the result never exceeds the history kept.
    func windowSamples(sampleInterval: Duration) -> Int {
        guard sampleInterval > .zero else {
            return 1
        }
        let samples = Int((window / sampleInterval).rounded(.down))
        return min(max(samples, 1), History.length)
    }

    private static func clampedPercent(_ percent: Int) -> Int {
        min(max(percent, minimumCPUPercent), maximumCPUPercent)
    }
}
