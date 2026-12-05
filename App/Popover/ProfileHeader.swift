import DevCenterCore
import SwiftUI

/// Colima profile line: status, allocated resources and a start/stop button.
struct ProfileHeader: View {
    let profile: ColimaProfile
    let actionState: ActionState<ProfileAction>?
    let onAction: (ProfileAction) -> Void

    /// Stop waits here for confirmation because it stops every container of the profile.
    @State private var isConfirmingStop = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                StatusDot(color: profile.isRunning ? .green : .secondary)
                    .hoverHint(profile.isRunning ? "Running" : "Stopped")
                Text(profile.name)
                    .font(.subheadline.bold())
                Spacer()
                statusText
                actionButton
            }
            if isConfirmingStop {
                ConfirmationBar(
                    message: "Stop \(profile.name)? Its containers stop too.",
                    confirmTitle: "Stop",
                    onConfirm: {
                        isConfirmingStop = false
                        onAction(.stop)
                    },
                    onCancel: {
                        isConfirmingStop = false
                    }
                )
            }
            if case .failed(let error) = actionState {
                Text(error.localizedText)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
    }

    @ViewBuilder
    private var statusText: some View {
        if case .running(let action) = actionState {
            Text(action == .start ? "Starting…" : "Stopping…")
                .font(.caption)
                .foregroundStyle(.secondary)
        } else if profile.isRunning {
            Text("\(profile.cpuCount) CPU · \(MetricFormat.bytes(profile.memoryBytes))")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        } else {
            Text("Stopped")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var actionButton: some View {
        if case .running = actionState {
            ProgressView()
                .controlSize(.small)
        } else {
            let action = ProfileAction.available(isRunning: profile.isRunning)
            Button {
                request(action)
            } label: {
                Image(systemName: action == .start ? "play.fill" : "stop.fill")
            }
            .buttonStyle(.borderless)
            .hoverHint(action == .start ? "Start Colima" : "Stop Colima")
        }
    }

    private func request(_ action: ProfileAction) {
        if action.needsConfirmation {
            isConfirmingStop = true
            return
        }
        onAction(action)
    }
}
