import DevCenterCore
import SwiftUI

/// Disk, battery, temperature, load and uptime in a two-column grid.
struct SystemInfoRow: View {
    let info: SystemInfo?

    var body: some View {
        SectionCard {
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                GridRow {
                    Label(diskText, systemImage: "internaldrive")
                    Label(MetricFormat.temperature(celsius: info?.cpuTemperatureCelsius), systemImage: "thermometer.medium")
                }
                GridRow {
                    Label(MetricFormat.load(info?.load), systemImage: "chart.bar.xaxis")
                        .help("Load average (1, 5, 15 min)")
                    Label(MetricFormat.uptime(since: info?.bootDate), systemImage: "clock")
                        .help("Uptime")
                }
                if let battery = info?.battery {
                    GridRow {
                        Label(MetricFormat.percent(battery.percent), systemImage: batterySymbol(battery))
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

    private func batterySymbol(_ battery: BatteryStatus) -> String {
        battery.isCharging ? "battery.100.bolt" : "battery.75"
    }
}
