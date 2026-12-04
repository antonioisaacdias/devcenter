import Darwin
import Foundation

/// System load averages (runnable threads) over 1, 5 and 15 minutes.
public struct LoadAverage: Sendable, Equatable {
    public let oneMinute: Double
    public let fiveMinutes: Double
    public let fifteenMinutes: Double

    init(oneMinute: Double, fiveMinutes: Double, fifteenMinutes: Double) {
        self.oneMinute = oneMinute
        self.fiveMinutes = fiveMinutes
        self.fifteenMinutes = fifteenMinutes
    }
}

/// Reads load averages and boot time.
struct LoadSampler {
    private static let averageCount: Int32 = 3
    private static let microsecondsPerSecond = 1_000_000.0

    func sampleLoad() -> LoadAverage? {
        var loads = [Double](repeating: 0, count: Int(Self.averageCount))
        guard getloadavg(&loads, Self.averageCount) == Self.averageCount else {
            return nil
        }
        return LoadAverage(oneMinute: loads[0], fiveMinutes: loads[1], fifteenMinutes: loads[2])
    }

    func sampleBootDate() -> Date? {
        guard let bootTime = Sysctl.value(named: "kern.boottime", as: timeval.self) else {
            return nil
        }
        let seconds = Double(bootTime.tv_sec) + Double(bootTime.tv_usec) / Self.microsecondsPerSecond
        return Date(timeIntervalSince1970: seconds)
    }
}
