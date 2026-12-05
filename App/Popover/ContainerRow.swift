import DevCenterCore
import SwiftUI

struct ContainerRow: View {
    private static let staleOpacity = 0.5

    let container: Container
    let usage: ContainerUsage?
    let actionState: ActionState<ContainerAction>?
    /// The list could not be refreshed; this row shows the last known data.
    let isStale: Bool
    let onAction: (ContainerAction) -> Void

    /// Destructive action waiting for the user's confirmation.
    @State private var pendingAction: ContainerAction?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                StatusDot(color: stateColor)
                    .hoverHint(verbatim: container.statusText)
                VStack(alignment: .leading, spacing: 0) {
                    Text(container.name)
                        .lineLimit(1)
                        .hoverHint(verbatim: container.statusText)
                    Text(container.image)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .hoverHint(verbatim: container.image)
                    if !container.publishedPorts.isEmpty {
                        PortLinks(ports: container.publishedPorts)
                    }
                }
                Spacer()
                if container.state == .running {
                    Text(usageText)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .hoverHint("CPU · Memory")
                }
                actionButtons
            }
            if let pendingAction {
                ConfirmationBar(
                    message: "Remove \(container.name)?",
                    confirmTitle: pendingAction.title,
                    onConfirm: {
                        self.pendingAction = nil
                        onAction(pendingAction)
                    },
                    onCancel: {
                        self.pendingAction = nil
                    }
                )
            }
            if case .failed(let error) = actionState {
                Text(error.localizedText)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
        .opacity(isStale ? Self.staleOpacity : 1)
    }

    @ViewBuilder
    private var actionButtons: some View {
        if case .running = actionState {
            ProgressView()
                .controlSize(.small)
        } else {
            ForEach(ContainerAction.available(for: container.state), id: \.self) { action in
                Button {
                    request(action)
                } label: {
                    Image(systemName: action.symbolName)
                }
                .buttonStyle(.borderless)
                .hoverHint(action.title)
            }
        }
    }

    private func request(_ action: ContainerAction) {
        if action.needsConfirmation {
            pendingAction = action
            return
        }
        onAction(action)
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

/// Host ports as "3310→3306". TCP ports open http://localhost:<host port>; others are plain text.
private struct PortLinks: View {
    let ports: [ContainerPort]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(ports, id: \.self) { port in
                portView(port)
            }
        }
        .font(.caption2.monospacedDigit())
    }

    @ViewBuilder
    private func portView(_ port: ContainerPort) -> some View {
        let mapping = "\(port.publicPort.map(String.init) ?? "")→\(port.privatePort)"
        if let url = port.localURL {
            Link(destination: url) {
                Text(verbatim: mapping)
            }
            .hoverHint("Open \(url.absoluteString)")
        } else {
            Text(verbatim: mapping)
                .foregroundStyle(.secondary)
        }
    }
}

extension ContainerAction {
    fileprivate var symbolName: String {
        switch self {
        case .start:
            return "play.fill"
        case .stop:
            return "stop.fill"
        case .restart:
            return "arrow.clockwise"
        case .remove:
            return "trash"
        }
    }

    fileprivate var title: LocalizedStringKey {
        switch self {
        case .start:
            return "Start"
        case .stop:
            return "Stop"
        case .restart:
            return "Restart"
        case .remove:
            return "Remove"
        }
    }
}
