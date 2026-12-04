import Foundation
import IOKit.ps

/// State of the internal battery.
public struct BatteryStatus: Sendable, Equatable {
    /// Charge level, 0–100.
    public let percent: Double
    public let isCharging: Bool
    /// `nil` while charging or while macOS is still estimating.
    public let minutesRemaining: Int?

    public init(percent: Double, isCharging: Bool, minutesRemaining: Int?) {
        self.percent = percent
        self.isCharging = isCharging
        self.minutesRemaining = minutesRemaining
    }
}

/// Reads the internal battery. Returns `nil` on Macs without one.
struct BatterySampler {
    func sample() -> BatteryStatus? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue() else {
            return nil
        }
        guard let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else {
            return nil
        }
        for source in sources {
            guard let description = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any] else {
                continue
            }
            guard description[kIOPSTypeKey] as? String == kIOPSInternalBatteryType else {
                continue
            }
            return Self.status(from: description)
        }
        return nil
    }

    private static func status(from description: [String: Any]) -> BatteryStatus? {
        guard let current = description[kIOPSCurrentCapacityKey] as? Int,
              let maximum = description[kIOPSMaxCapacityKey] as? Int,
              maximum > 0
        else {
            return nil
        }
        let isCharging = description[kIOPSIsChargingKey] as? Bool ?? false
        let timeToEmpty = description[kIOPSTimeToEmptyKey] as? Int ?? -1
        let minutesRemaining: Int? = timeToEmpty > 0 ? timeToEmpty : nil
        return BatteryStatus(
            percent: Double(current) / Double(maximum) * 100,
            isCharging: isCharging,
            minutesRemaining: minutesRemaining
        )
    }
}
