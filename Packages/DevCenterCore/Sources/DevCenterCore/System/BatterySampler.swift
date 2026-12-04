import Foundation
import IOKit.ps

/// State of the internal battery.
public struct BatteryStatus: Sendable, Equatable {
    /// Charge level, 0–100.
    public let percent: Double
    public let isCharging: Bool
}

/// Reads the internal battery. Returns `nil` on Macs without one.
struct BatterySampler {
    private static let percentScale = 100.0

    func sample() -> BatteryStatus? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue() else {
            return nil
        }
        guard let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else {
            return nil
        }
        for source in sources {
            guard let description = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any]
            else {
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
        return BatteryStatus(
            percent: Double(current) / Double(maximum) * percentScale,
            isCharging: isCharging
        )
    }
}
