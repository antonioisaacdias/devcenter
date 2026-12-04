import DevCenterCore
import Foundation

/// Reads saved settings before any view exists (the composition root's `init`, where
/// `@AppStorage` is not available yet). Core clamps out-of-range values.
enum StoredSettings {
    static func pollingPlan(in defaults: UserDefaults = .standard) -> PollingPlan {
        let seconds = defaults.object(forKey: SettingsKeys.pollingBaseSeconds) as? Int
        return PollingPlan(baseSeconds: seconds ?? PollingPlan.defaultBaseSeconds)
    }

    static func alertThresholds(in defaults: UserDefaults = .standard) -> AlertThresholds {
        let ruleName = defaults.string(forKey: SettingsKeys.alertMemoryPressureRule)
        return AlertThresholds(
            cpuElevatedPercent: integer(SettingsKeys.alertCPUElevatedPercent, in: defaults)
                ?? AlertThresholds.defaultCPUElevatedPercent,
            cpuCriticalPercent: integer(SettingsKeys.alertCPUCriticalPercent, in: defaults)
                ?? AlertThresholds.defaultCPUCriticalPercent,
            windowSeconds: integer(SettingsKeys.alertWindowSeconds, in: defaults)
                ?? AlertThresholds.defaultWindowSeconds,
            memoryPressureRule: ruleName.flatMap(MemoryPressureRule.init(rawValue:))
                ?? AlertThresholds.defaultMemoryPressureRule
        )
    }

    private static func integer(_ key: String, in defaults: UserDefaults) -> Int? {
        defaults.object(forKey: key) as? Int
    }
}
