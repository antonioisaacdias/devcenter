import DevCenterCore
import SwiftUI

struct CPUSection: View {
    let usage: CPUUsage?
    let history: [Double]

    var body: some View {
        SectionCard {
            SectionHeader(title: "CPU", value: MetricFormat.percent(usage?.totalPercent))
            HistoryChart(
                series: [HistorySeries(id: "cpu", values: history, color: .blue)],
                upperBound: HistoryChart.percentUpperBound)
            if let perCore = usage?.perCorePercent, !perCore.isEmpty {
                CoreBars(percents: perCore)
            }
        }
    }
}

/// One thin vertical bar per core, filled to its usage.
private struct CoreBars: View {
    private static let height: CGFloat = 18
    private static let percentScale = 100.0

    let percents: [Double]

    var body: some View {
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(Array(percents.enumerated()), id: \.offset) { index, percent in
                ZStack(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(.quaternary)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(.blue.gradient)
                        .frame(height: Self.height * min(max(percent, 0), Self.percentScale) / Self.percentScale)
                }
                .frame(height: Self.height)
                .hoverHint("Core \(index + 1): \(MetricFormat.percent(percent))")
            }
        }
        .transaction { transaction in
            transaction.animation = nil
        }
    }
}
