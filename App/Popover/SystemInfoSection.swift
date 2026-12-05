import DevCenterCore
import SwiftUI

/// Disk, temperature, load, uptime and battery in a two-column grid.
struct SystemInfoSection: View {
    let info: SystemInfo?

    var body: some View {
        SectionCard {
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                GridRow {
                    Label(diskText, systemImage: "internaldrive")
                        .hoverHint("Disk used / total")
                    Label(
                        MetricFormat.temperature(celsius: info?.cpuTemperatureCelsius),
                        systemImage: "thermometer.medium")
                    .hoverHint("CPU temperature")
                }
                GridRow {
                    Label(MetricFormat.load(info?.load), systemImage: "chart.bar.xaxis")
                        .hoverHint("Load average (1, 5, 15 min)")
                    Label(MetricFormat.uptime(since: info?.bootDate), systemImage: "clock")
                        .hoverHint("Uptime")
                }
                if let battery = info?.battery {
                    GridRow {
                        Label(MetricFormat.percent(battery.percent), systemImage: batterySymbol(battery))
                            .hoverHint(battery.isCharging ? "Battery (charging)" : "Battery")
                    }
                }
            }
            .font(.callout.monospacedDigit())
        }
    }

    private var diskText: String {
        guard let disk = info?.disk else {
            return MetricFormat.unavailable
        }
        return "\(MetricFormat.bytes(disk.usedBytes)) / \(MetricFormat.bytes(disk.totalBytes))"
    }

    /// SF Symbols has battery glyphs for 0, 25, 50, 75 and 100%; each entry covers charge
    /// below its limit, so the nearest glyph wins.
    private static let batterySymbols: [(belowPercent: Double, name: String)] = [
        (12.5, "battery.0"),
        (37.5, "battery.25"),
        (62.5, "battery.50"),
        (87.5, "battery.75"),
    ]
    private static let fullBatterySymbol = "battery.100"
    private static let chargingBatterySymbol = "battery.100.bolt"

    private func batterySymbol(_ battery: BatteryStatus) -> String {
        if battery.isCharging {
            return Self.chargingBatterySymbol
        }
        let match = Self.batterySymbols.first { battery.percent < $0.belowPercent }
        return match?.name ?? Self.fullBatterySymbol
    }
}
