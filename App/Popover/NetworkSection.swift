import DevCenterCore
import SwiftUI

struct NetworkSection: View {
    let snapshot: NetworkSnapshot?
    let downloadHistory: [Double]
    let uploadHistory: [Double]

    var body: some View {
        SectionCard {
            HStack {
                Text("Network")
                    .font(.headline)
                Spacer()
                Label(
                    MetricFormat.rate(bytesPerSecond: snapshot?.rate?.downloadBytesPerSecond), systemImage: "arrow.down"
                )
                .foregroundStyle(.green)
                .hoverHint("Download")
                Label(MetricFormat.rate(bytesPerSecond: snapshot?.rate?.uploadBytesPerSecond), systemImage: "arrow.up")
                    .foregroundStyle(.orange)
                    .hoverHint("Upload")
            }
            .font(.callout.monospacedDigit())
            HistoryChart(series: [
                HistorySeries(id: "download", values: downloadHistory, color: .green),
                HistorySeries(id: "upload", values: uploadHistory, color: .orange),
            ])
            Text(interfaceDescription)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var interfaceDescription: String {
        guard let snapshot else {
            return MetricFormat.unavailable
        }
        return "\(snapshot.interfaceName) · \(snapshot.ipv4Address ?? MetricFormat.unavailable)"
    }
}
