import DevCenterCore
import SwiftUI

/// Root view for containers: reads `ContainerMonitor` and passes plain values to the rows.
struct ContainersSection: View {
    @Environment(ContainerMonitor.self) private var monitor

    var body: some View {
        SectionCard {
            Text("Containers")
                .font(.headline)
            content
        }
    }

    @ViewBuilder
    private var content: some View {
        switch monitor.state {
        case .loading:
            ProgressView()
                .controlSize(.small)
        case .colimaNotInstalled:
            StatusMessage(text: "Colima is not installed")
        case .unavailable(let error):
            StatusMessage(text: error.localizedText)
        case .loaded(let groups):
            if groups.isEmpty {
                StatusMessage(text: "No Docker profiles")
            }
            ForEach(groups) { group in
                profileView(group)
            }
        }
    }

    private func profileView(_ group: ProfileContainers) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ProfileHeader(
                profile: group.profile,
                actionState: monitor.profileActionStates[group.profile.id]
            ) { action in
                monitor.perform(action, on: group.profile)
            }
            if let error = group.refreshError {
                StatusMessage(text: error.localizedText)
            }
            if group.profile.isRunning, group.containers.isEmpty {
                StatusMessage(text: "No containers")
            }
            ForEach(group.containers) { container in
                ContainerRow(
                    container: container,
                    usage: monitor.usageByContainerID[container.id],
                    actionState: monitor.actionStates[container.id],
                    isStale: group.refreshError != nil
                ) { action in
                    monitor.perform(action, on: container, in: group.profile)
                }
            }
        }
    }
}

private struct StatusMessage: View {
    let text: LocalizedStringKey

    var body: some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.secondary)
    }
}
