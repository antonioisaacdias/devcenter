import DevCenterCore
import SwiftUI

struct TopProcessesSection: View {
    private enum Ranking: Hashable {
        case cpu
        case memory
    }

    let topProcesses: TopProcesses?
    @State private var ranking = Ranking.cpu

    var body: some View {
        SectionCard {
            HStack {
                Text("Top processes")
                    .font(.headline)
                Spacer()
                Picker("Ranking", selection: $ranking) {
                    Text("CPU").tag(Ranking.cpu)
                    Text("Memory").tag(Ranking.memory)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }
            ForEach(rows) { process in
                HStack {
                    Text(process.name)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .hoverHint(verbatim: process.name)
                    Spacer()
                    Text(value(for: process))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .font(.callout)
            }
        }
    }

    private var rows: [ProcessUsage] {
        guard let topProcesses else {
            return []
        }
        switch ranking {
        case .cpu:
            return topProcesses.byCPU
        case .memory:
            return topProcesses.byMemory
        }
    }

    private func value(for process: ProcessUsage) -> String {
        switch ranking {
        case .cpu:
            return MetricFormat.percent(process.cpuPercent)
        case .memory:
            return MetricFormat.bytes(process.residentBytes)
        }
    }
}
