import DevCenterCore
import SwiftUI

struct CPUSection: View {
    let usage: CPUUsage?
    let history: [Double]

    var body: some View {
        SectionCard {
            SectionHeader(title: "CPU", value: MetricFormat.percent(usage?.totalPercent))
            HistoryChart(series: [HistorySeries(id: "cpu", values: history, color: .blue)], upperBound: 100)
            if let perCore = usage?.perCorePercent, !perCore.isEmpty {
                CoreBars(percents: perCore)
            }
        }
    }
}

/// One thin vertical bar per core, filled to its usage.
private struct CoreBars: View {
    private static let height: CGFloat = 18

    let percents: [Double]

    var body: some View {
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(Array(percents.enumerated()), id: \.offset) { _, percent in
                ZStack(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(.quaternary)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(.blue.gradient)
                        .frame(height: Self.height * min(max(percent, 0), 100) / 100)
                }
                .frame(height: Self.height)
            }
        }
        .transaction { transaction in
            transaction.animation = nil
        }
    }
}
