import DevCenterCore
import SwiftUI

struct ProjectCacheList: View {
    private static let indent: CGFloat = 12

    let entries: [DiskCleanupEntry]
    let cleaningIDs: Set<DiskCleanupEntry.ID>
    let selectedIDs: Set<DiskCleanupEntry.ID>?
    let onClean: (DiskCleanupEntry) -> Void
    let onToggleSelection: (DiskCleanupEntry) -> Void

    @State private var isExpanded = false
    @State private var pendingID: DiskCleanupEntry.ID?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Button {
                isExpanded.toggle()
            } label: {
                Label("\(entries.count) folders", systemImage: isExpanded ? "chevron.down" : "chevron.right")
            }
            .buttonStyle(.borderless)
            .font(.caption)
            if isExpanded {
                ForEach(entries) { entry in
                    row(entry)
                }
            }
        }
        .padding(.leading, Self.indent)
    }

    private func row(_ entry: DiskCleanupEntry) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(verbatim: Self.shortName(of: entry.url))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .hoverHint(verbatim: (entry.url.path as NSString).abbreviatingWithTildeInPath)
                Spacer()
                Text(MetricFormat.bytes(entry.bytes))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                if cleaningIDs.contains(entry.id) {
                    ProgressView()
                        .controlSize(.small)
                } else if let selectedIDs {
                    SelectionBox(mark: selectedIDs.contains(entry.id) ? .on : .off) {
                        onToggleSelection(entry)
                    }
                } else {
                    Button {
                        pendingID = entry.id
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.borderless)
                    .hoverHint("Delete")
                }
            }
            if pendingID == entry.id, selectedIDs == nil {
                ConfirmationBar(
                    message: "Delete \(Self.shortName(of: entry.url)) (\(MetricFormat.bytes(entry.bytes)))?",
                    confirmTitle: "Delete",
                    onConfirm: {
                        pendingID = nil
                        onClean(entry)
                    },
                    onCancel: {
                        pendingID = nil
                    }
                )
            }
        }
        .font(.caption)
    }

    private static func shortName(of url: URL) -> String {
        "\(url.deletingLastPathComponent().lastPathComponent)/\(url.lastPathComponent)"
    }
}
