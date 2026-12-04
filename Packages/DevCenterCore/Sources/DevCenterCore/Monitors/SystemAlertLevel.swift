/// Overall health shown by the menu bar icon color.
public enum SystemAlertLevel: Int, Sendable, Comparable {
    case normal
    case elevated
    case critical

    public static func < (lhs: SystemAlertLevel, rhs: SystemAlertLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    /// The worse of the sustained CPU level and the memory pressure level.
    public static func level(
        cpuHistory: [Double],
        pressure: MemoryPressure?,
        thresholds: AlertThresholds
    ) -> SystemAlertLevel {
        max(cpuLevel(cpuHistory: cpuHistory, thresholds: thresholds), pressureLevel(pressure, rule: thresholds.memoryPressureRule))
    }

    static func cpuLevel(cpuHistory: [Double], thresholds: AlertThresholds) -> SystemAlertLevel {
        guard cpuHistory.count >= thresholds.cpuWindowSamples else {
            return .normal
        }
        let window = cpuHistory.suffix(thresholds.cpuWindowSamples)
        let average = window.reduce(0, +) / Double(window.count)
        if average >= thresholds.cpuCriticalPercent {
            return .critical
        }
        if average >= thresholds.cpuElevatedPercent {
            return .elevated
        }
        return .normal
    }

    static func pressureLevel(_ pressure: MemoryPressure?, rule: MemoryPressureRule) -> SystemAlertLevel {
        guard let pressure, rule != .ignore else {
            return .normal
        }
        switch pressure {
        case .critical:
            return .critical
        case .warning:
            return rule == .warningAndCritical ? .elevated : .normal
        case .normal:
            return .normal
        }
    }
}

/// Which memory pressure levels color the icon.
public enum MemoryPressureRule: String, Sendable, CaseIterable {
    case ignore
    case criticalOnly
    case warningAndCritical
}

/// User-configurable limits for `SystemAlertLevel`.
public struct AlertThresholds: Sendable, Equatable {
    public static let defaultCPUElevatedPercent = 80
    public static let defaultCPUCriticalPercent = 95
    public static let defaultWindowSeconds = 10
    public static let allowedWindowSeconds = [5, 10, 30, 60]
    public static let defaultMemoryPressureRule = MemoryPressureRule.warningAndCritical

    /// Average CPU (0–100) over the window that turns the icon orange.
    public let cpuElevatedPercent: Double
    /// Average CPU (0–100) over the window that turns the icon red. Never below `cpuElevatedPercent`.
    public let cpuCriticalPercent: Double
    /// Number of live samples averaged; at least 1.
    public let cpuWindowSamples: Int
    public let memoryPressureRule: MemoryPressureRule

    /// Converts the window from time to samples, since samples arrive once per base interval.
    public init(
        cpuElevatedPercent: Int,
        cpuCriticalPercent: Int,
        windowSeconds: Int,
        baseIntervalSeconds: Int,
        memoryPressureRule: MemoryPressureRule
    ) {
        self.cpuElevatedPercent = Double(cpuElevatedPercent)
        self.cpuCriticalPercent = Double(max(cpuCriticalPercent, cpuElevatedPercent))
        self.cpuWindowSamples = max(1, windowSeconds / max(1, baseIntervalSeconds))
        self.memoryPressureRule = memoryPressureRule
    }
}
