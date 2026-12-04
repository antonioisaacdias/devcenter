import DevCenterCore
import SwiftUI

struct ContainerRow: View {
    let container: Container
    let usage: ContainerUsage?
    let actionState: ContainerActionState?
    /// The list could not be refreshed; this row shows the last known data.
    let isStale: Bool
    let onAction: (ContainerAction) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Circle()
                    .fill(stateColor)
                    .frame(width: 6, height: 6)
                VStack(alignment: .leading, spacing: 0) {
                    Text(container.name)
                        .lineLimit(1)
                    Text(container.image)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    if !container.publishedPorts.isEmpty {
                        PortLinks(ports: container.publishedPorts)
                    }
                }
                Spacer()
                if container.state == .running {
                    Text(usageText)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                actionButtons
            }
            if case .failed(let error) = actionState {
                Text(error.localizedText)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
        .opacity(isStale ? 0.5 : 1)
    }

    @ViewBuilder
    private var actionButtons: some View {
        if case .running = actionState {
            ProgressView()
                .controlSize(.small)
        } else {
            ForEach(ContainerAction.available(for: container.state), id: \.self) { action in
                Button {
                    onAction(action)
                } label: {
                    Image(systemName: action.symbolName)
                }
                .buttonStyle(.borderless)
                .help(action.title)
            }
        }
    }

    private var usageText: String {
        let cpu = MetricFormat.percent(usage?.cpuPercent)
        let memory = MetricFormat.bytes(usage?.memoryUsedBytes)
        return "\(cpu) · \(memory)"
    }

    private var stateColor: Color {
        switch container.state {
        case .running:
            return .green
        case .restarting, .paused, .created:
            return .orange
        case .exited, .dead, .removing, .unknown:
            return .secondary
        }
    }
}

/// Host ports as "3310→3306"; each opens http://localhost:<host port>.
private struct PortLinks: View {
    let ports: [ContainerPort]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(ports, id: \.self) { port in
                if let hostPort = port.publicPort, let url = URL(string: "http://localhost:\(hostPort)") {
                    Link("\(hostPort)→\(port.privatePort)", destination: url)
                        .font(.caption2.monospacedDigit())
                }
            }
        }
    }
}

private extension ContainerAction {
    var symbolName: String {
        switch self {
        case .start:
            return "play.fill"
        case .stop:
            return "stop.fill"
        case .restart:
            return "arrow.clockwise"
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .start:
            return "Start"
        case .stop:
            return "Stop"
        case .restart:
            return "Restart"
        }
    }
}
