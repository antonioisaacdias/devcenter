import DevCenterCore
import SwiftUI

struct MemorySection: View {
    let usage: MemoryUsage?

    var body: some View {
        SectionCard {
            HStack {
                SectionHeader(title: "Memory", value: usedOfTotal)
                if let pressure = usage?.pressure {
                    PressureBadge(pressure: pressure)
                }
            }
            if let usage {
                MemoryBreakdownBar(usage: usage)
                MemoryLegend(usage: usage)
            }
        }
    }

    private var usedOfTotal: String {
        guard let usage else {
            return MetricFormat.unavailable
        }
        return "\(MetricFormat.bytes(usage.usedBytes)) / \(MetricFormat.bytes(usage.totalBytes))"
    }
}

/// Memory categories in the order and colors used by the bar and the legend.
private enum MemoryCategory: CaseIterable {
    case app
    case wired
    case compressed
    case free

    var title: LocalizedStringKey {
        switch self {
        case .app:
            return "App"
        case .wired:
            return "Wired"
        case .compressed:
            return "Compressed"
        case .free:
            return "Free"
        }
    }

    var color: Color {
        switch self {
        case .app:
            return .purple
        case .wired:
            return .orange
        case .compressed:
            return .yellow
        case .free:
            return .secondary.opacity(0.3)
        }
    }

    func bytes(in usage: MemoryUsage) -> UInt64 {
        switch self {
        case .app:
            return usage.appBytes
        case .wired:
            return usage.wiredBytes
        case .compressed:
            return usage.compressedBytes
        case .free:
            return usage.freeBytes
        }
    }
}

private struct MemoryBreakdownBar: View {
    let usage: MemoryUsage

    var body: some View {
        GeometryReader { proxy in
            HStack(spacing: 1) {
                ForEach(MemoryCategory.allCases, id: \.self) { category in
                    Rectangle()
                        .fill(category.color)
                        .frame(width: proxy.size.width * share(of: category))
                }
            }
        }
        .frame(height: 10)
        .clipShape(RoundedRectangle(cornerRadius: 3))
    }

    private func share(of category: MemoryCategory) -> CGFloat {
        guard usage.totalBytes > 0 else {
            return 0
        }
        return CGFloat(category.bytes(in: usage)) / CGFloat(usage.totalBytes)
    }
}

private struct MemoryLegend: View {
    let usage: MemoryUsage

    var body: some View {
        HStack(spacing: 10) {
            ForEach(MemoryCategory.allCases, id: \.self) { category in
                HStack(spacing: 3) {
                    Circle()
                        .fill(category.color)
                        .frame(width: 6, height: 6)
                    Text(category.title)
                    Text(MetricFormat.bytes(category.bytes(in: usage)))
                        .monospacedDigit()
                }
            }
            Spacer(minLength: 0)
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        HStack {
            Text("Swap")
            Spacer()
            Text(MetricFormat.bytes(usage.swapUsedBytes))
                .monospacedDigit()
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}

private struct PressureBadge: View {
    let pressure: MemoryPressure

    var body: some View {
        Text(title)
            .font(.caption2.bold())
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.2), in: Capsule())
            .foregroundStyle(color)
    }

    private var title: LocalizedStringKey {
        switch pressure {
        case .normal:
            return "Normal"
        case .warning:
            return "Warning"
        case .critical:
            return "Critical"
        }
    }

    private var color: Color {
        switch pressure {
        case .normal:
            return .green
        case .warning:
            return .orange
        case .critical:
            return .red
        }
    }
}
