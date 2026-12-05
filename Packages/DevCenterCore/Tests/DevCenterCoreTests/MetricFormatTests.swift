import Foundation
import Testing

@testable import DevCenterCore

struct MetricFormatTests {
    private let english = Locale(identifier: "en_US")
    private let portuguese = Locale(identifier: "pt_BR")

    @Test func nilBecomesPlaceholder() {
        #expect(MetricFormat.bytes(nil) == "—")
        #expect(MetricFormat.rate(bytesPerSecond: nil) == "—")
        #expect(MetricFormat.percent(nil) == "—")
        #expect(MetricFormat.temperature(celsius: nil) == "—")
        #expect(MetricFormat.load(nil) == "—")
        #expect(MetricFormat.uptime(since: nil) == "—")
    }

    @Test func bytesUseTheLocaleDecimalSeparator() {
        let gibibyteAndHalf: UInt64 = 1_610_612_736
        #expect(MetricFormat.bytes(gibibyteAndHalf, locale: english) == "1.5 GB")
        #expect(MetricFormat.bytes(gibibyteAndHalf, locale: portuguese) == "1,5 GB")
    }

    @Test func bytesDropDecimalsAboveOneHundred() {
        let disk: UInt64 = 459_440_000_000
        #expect(MetricFormat.bytes(disk, locale: english) == "428 GB")
    }

    @Test func smallAndZeroValuesStayNumeric() {
        #expect(MetricFormat.bytes(946, locale: english) == "946 B")
        #expect(MetricFormat.rate(bytesPerSecond: 0, locale: english) == "0 B/s")
    }

    @Test func rateAddsPerSecondSuffix() {
        #expect(MetricFormat.rate(bytesPerSecond: 2048, locale: english) == "2.0 KB/s")
    }

    @Test func loadShowsThreeAverages() {
        let load = LoadAverage(oneMinute: 1.2, fiveMinutes: 0.95, fifteenMinutes: 0.8)
        #expect(MetricFormat.load(load, locale: english) == "1.20 0.95 0.80")
    }

    @Test func uptimeKeepsTwoLargestUnits() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let boot = now.addingTimeInterval(-(3 * 86_400 + 4 * 3_600 + 5 * 60))
        let text = MetricFormat.uptime(since: boot, now: now, locale: english)
        #expect(text.contains("3d"))
        #expect(text.contains("4h"))
        #expect(!text.contains("5m"))
    }

    @Test func percentRoundsToWholeNumber() {
        #expect(MetricFormat.percent(23.4, locale: english) == "23%")
        #expect(MetricFormat.percent(23.4, locale: portuguese).hasPrefix("23"))
    }

    @Test func loadUsesTheLocaleDecimalSeparator() {
        let load = LoadAverage(oneMinute: 1.2, fiveMinutes: 0.95, fifteenMinutes: 0.8)
        #expect(MetricFormat.load(load, locale: portuguese) == "1,20 0,95 0,80")
    }

    @Test func uptimeIsLocalized() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let boot = now.addingTimeInterval(-(2 * 3_600 + 30 * 60))
        let text = MetricFormat.uptime(since: boot, now: now, locale: portuguese)
        #expect(text.contains("2"))
        #expect(text.contains("30"))
    }

    @Test func temperatureRoundsToWholeDegrees() {
        #expect(MetricFormat.temperature(celsius: 44.6) == "45°C")
    }
}
