import DevCenterCore
import SwiftUI

struct DiskCleanupRow: View {
    let title: String
    let hint: String
    let detail: String?
    let state: DiskCleanupState
    let isIncomplete: Bool
    let isCleanable: Bool
    let selection: DiskCleanupSelection.Mark?
    let onClean: () -> Void
    let onReveal: () -> Void
    let onGrantAccess: () -> Void
    let onToggleSelection: () -> Void

    @State private var isConfirming = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(title)
                    .lineLimit(1)
                    .hoverHint(verbatim: hint)
                Spacer()
                trailing
            }
            if let detail {
                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            if isIncomplete {
                Text("Some files could not be deleted")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            if isConfirming, selection == nil, case .measured(let bytes) = state {
                ConfirmationBar(
                    message: "Delete \(title) (\(MetricFormat.bytes(bytes)))?",
                    confirmTitle: "Delete",
                    onConfirm: {
                        isConfirming = false
                        onClean()
                    },
                    onCancel: {
                        isConfirming = false
                    }
                )
            }
        }
        .font(.callout)
    }

    @ViewBuilder
    private var trailing: some View {
        switch state {
        case .measuring, .cleaning:
            ProgressView()
                .controlSize(.small)
        case .noAccess:
            Button("Grant access", action: onGrantAccess)
                .buttonStyle(.link)
                .font(.caption)
                .hoverHint("DevCenter needs Full Disk Access to read this folder")
        case .measured(let bytes):
            Text(MetricFormat.bytes(bytes))
                .monospacedDigit()
                .foregroundStyle(.secondary)
            actionButton
        }
    }

    @ViewBuilder
    private var actionButton: some View {
        if let selection, isCleanable {
            SelectionBox(mark: selection, onToggle: onToggleSelection)
        } else if isCleanable {
            Button {
                isConfirming = true
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .hoverHint("Delete")
        } else {
            Button(action: onReveal) {
                Image(systemName: "folder")
            }
            .buttonStyle(.borderless)
            .hoverHint("Show in Finder")
        }
    }
}
