/// Overall health shown by the menu bar icon color.
public enum SystemAlertLevel: Int, Sendable, Comparable {
    case normal
    case elevated
    case critical

    public static func < (lhs: SystemAlertLevel, rhs: SystemAlertLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    /// The worse of the sustained CPU level and the memory pressure level.
    /// `windowSamples` is how many of the newest CPU samples are averaged.
    static func level(
        cpuHistory: [Double],
        pressure: MemoryPressure?,
        thresholds: AlertThresholds,
        windowSamples: Int
    ) -> SystemAlertLevel {
        let cpu = cpuLevel(cpuHistory: cpuHistory, thresholds: thresholds, windowSamples: windowSamples)
        let memory = pressureLevel(pressure, rule: thresholds.memoryPressureRule)
        return max(cpu, memory)
    }

    static func cpuLevel(cpuHistory: [Double], thresholds: AlertThresholds, windowSamples: Int) -> SystemAlertLevel {
        guard windowSamples > 0, cpuHistory.count >= windowSamples else {
            return .normal
        }
        let window = cpuHistory.suffix(windowSamples)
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
        guard let pressure else {
            return .normal
        }
        switch (pressure, rule) {
        case (_, .ignore), (.normal, _):
            return .normal
        case (.critical, _):
            return .critical
        case (.warning, .warningAndCritical):
            return .elevated
        case (.warning, .criticalOnly):
            return .normal
        }
    }
}
