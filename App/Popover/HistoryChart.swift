import Charts
import DevCenterCore
import SwiftUI

/// One line of a history chart.
struct HistorySeries: Identifiable {
    let id: String
    let values: [Double]
    let color: Color
}

/// Area chart of the last `History.length` samples. Animations are off because data
/// changes every second.
struct HistoryChart: View {
    /// Y axis top for charts of 0–100 percentages.
    static let percentUpperBound = 100.0
    private static let height: CGFloat = 40
    /// Smallest Y axis top for auto-scaled charts, so an all-zero series still draws.
    private static let minimumAutoUpperBound = 1.0

    let series: [HistorySeries]
    /// Fixed top of the Y axis (100 for percentages); `nil` scales to the data.
    var upperBound: Double?

    var body: some View {
        Chart {
            ForEach(series) { line in
                ForEach(Array(line.values.enumerated()), id: \.offset) { index, value in
                    AreaMark(
                        x: .value("Sample", index),
                        y: .value("Value", value),
                        series: .value("Series", line.id)
                    )
                    .foregroundStyle(line.color.opacity(0.25))
                    LineMark(
                        x: .value("Sample", index),
                        y: .value("Value", value),
                        series: .value("Series", line.id)
                    )
                    .foregroundStyle(line.color)
                    .lineStyle(StrokeStyle(lineWidth: 1))
                }
            }
        }
        .chartXScale(domain: 0...(History.length - 1))
        .chartYScale(domain: 0...yAxisTop)
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .frame(height: Self.height)
        .transaction { transaction in
            transaction.animation = nil
        }
    }

    private var yAxisTop: Double {
        if let upperBound {
            return upperBound
        }
        let peak = series.flatMap(\.values).max() ?? 0
        return max(peak, Self.minimumAutoUpperBound)
    }
}
