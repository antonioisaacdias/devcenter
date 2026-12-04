import Foundation

/// Turns raw metric values into short display strings. `nil` always becomes `unavailable`.
public enum MetricFormat {
    /// Placeholder shown when a metric could not be read.
    public static let unavailable = "—"

    private static let byteUnits = ["B", "KB", "MB", "GB", "TB"]
    private static let bytesPerUnit = 1024.0
    /// From this value up, sizes show no decimals ("428 GB" rather than "427.9 GB").
    private static let wholeNumberThreshold = 100.0
    private static let percentScale = 100.0

    /// Binary units (1 KB = 1024 B) with one decimal below 100 and none above,
    /// e.g. "946 B", "1.5 GB", "428 GB". Never spells out "Zero".
    public static func bytes(_ bytes: UInt64?, locale: Locale = .current) -> String {
        guard let bytes else {
            return unavailable
        }
        var value = Double(bytes)
        var unitIndex = 0
        while value >= bytesPerUnit, unitIndex < byteUnits.count - 1 {
            value /= bytesPerUnit
            unitIndex += 1
        }
        let digits = fractionDigits(for: value, unitIndex: unitIndex)
        let number = value.formatted(.number.precision(.fractionLength(digits)).grouping(.never).locale(locale))
        return "\(number) \(byteUnits[unitIndex])"
    }

    private static func fractionDigits(for value: Double, unitIndex: Int) -> Int {
        if unitIndex == 0 {
            return 0
        }
        if value >= wholeNumberThreshold {
            return 0
        }
        return 1
    }

    public static func rate(bytesPerSecond: Double?, locale: Locale = .current) -> String {
        guard let bytesPerSecond, bytesPerSecond.isFinite else {
            return unavailable
        }
        let wholeBytes = UInt64(max(0, bytesPerSecond.rounded()))
        return bytes(wholeBytes, locale: locale) + "/s"
    }

    /// - Parameter percent: value from 0 to 100.
    public static func percent(_ percent: Double?, locale: Locale = .current) -> String {
        guard let percent, percent.isFinite else {
            return unavailable
        }
        let fraction = percent / percentScale
        return fraction.formatted(.percent.precision(.fractionLength(0)).locale(locale))
    }

    /// Load averages as "1.20 0.95 0.80".
    public static func load(_ load: LoadAverage?, locale: Locale = .current) -> String {
        guard let load else {
            return unavailable
        }
        let style = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(2)).locale(locale)
        return [load.oneMinute, load.fiveMinutes, load.fifteenMinutes]
            .map { $0.formatted(style) }
            .joined(separator: " ")
    }

    /// Time since boot with the two largest units, e.g. "3d 4h" or "5h 12m".
    public static func uptime(since bootDate: Date?, now: Date = Date(), locale: Locale = .current) -> String {
        guard let bootDate, now > bootDate else {
            return unavailable
        }
        let elapsed = Duration.seconds(now.timeIntervalSince(bootDate))
        let style = Duration.UnitsFormatStyle(
            allowedUnits: [.days, .hours, .minutes],
            width: .narrow,
            maximumUnitCount: 2
        )
        return elapsed.formatted(style.locale(locale))
    }

    /// Always Celsius: the sensors report it, and the menu bar app has no unit setting.
    public static func temperature(celsius: Double?) -> String {
        guard let celsius, celsius.isFinite else {
            return unavailable
        }
        return "\(Int(celsius.rounded()))°C"
    }
}
