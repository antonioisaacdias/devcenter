import DevCenterCore
import SwiftUI

struct DiskCleanupSection: View {
    private static let fullDiskAccessURL = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")

    @Environment(DiskCleanupMonitor.self) private var monitor
    @Environment(\.openURL) private var openURL
    @State private var isSelecting = false
    @State private var selection = DiskCleanupSelection()
    @State private var isConfirmingSelection = false

    var body: some View {
        SectionCard {
            header
            ForEach(visibleItems, id: \.self) { item in
                row(item)
                if let entries = monitor.projectEntries[item], !entries.isEmpty {
                    ProjectCacheList(
                        entries: entries,
                        cleaningIDs: monitor.cleaningEntryIDs,
                        selection: isSelecting ? selection : nil,
                        onClean: { entry in
                            monitor.clean(entry, of: item)
                        },
                        onToggleSelection: { entry in
                            selection.toggle(entry)
                        }
                    )
                }
            }
            if isSelecting {
                selectionBar
            }
        }
    }

    private var header: some View {
        HStack {
            Text("Disk cleanup")
                .font(.headline)
            Spacer()
            if monitor.hasAnalyzed, !monitor.isBusy {
                Text(MetricFormat.bytes(monitor.reclaimableBytes))
                    .font(.headline.monospacedDigit())
                    .hoverHint("Can be freed")
            }
            if !isSelecting {
                if monitor.hasAnalyzed {
                    Button("Select") {
                        isSelecting = true
                    }
                    .controlSize(.small)
                    .disabled(monitor.isBusy)
                }
                Button(analyzeTitle) {
                    monitor.analyze()
                }
                .controlSize(.small)
                .disabled(monitor.isBusy)
            }
        }
    }

    @ViewBuilder
    private var selectionBar: some View {
        let count = selection.count
        let size = MetricFormat.bytes(monitor.bytes(of: selection))
        if isConfirmingSelection {
            ConfirmationBar(
                message: "Delete \(count) items (\(size))?",
                confirmTitle: "Delete",
                onConfirm: {
                    monitor.clean(selection)
                    endSelection()
                },
                onCancel: {
                    isConfirmingSelection = false
                }
            )
        } else {
            HStack {
                Text("\(count) selected (\(size))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Cancel") {
                    endSelection()
                }
                .controlSize(.small)
                Button("Delete…", role: .destructive) {
                    isConfirmingSelection = true
                }
                .controlSize(.small)
                .disabled(count == 0)
            }
        }
    }

    private var analyzeTitle: LocalizedStringKey {
        if monitor.hasAnalyzed {
            return "Analyze again"
        }
        return "Analyze"
    }

    private var visibleItems: [DiskCleanupItem] {
        DiskCleanupItem.allCases.filter { item in
            guard let state = monitor.states[item] else {
                return false
            }
            return state != .measured(bytes: 0)
        }
    }

    private func row(_ item: DiskCleanupItem) -> some View {
        DiskCleanupRow(
            title: item.title,
            hint: item.hint,
            detail: detail(for: item),
            state: monitor.states[item] ?? .measuring,
            isIncomplete: monitor.incompleteItems.contains(item),
            isCleanable: item.isCleanable,
            selection: isSelecting ? selection.mark(for: item, entries: monitor.projectEntries[item] ?? []) : nil,
            onClean: {
                monitor.clean(item)
            },
            onReveal: {
                if let url = monitor.url(of: item) {
                    openURL(url)
                }
            },
            onGrantAccess: {
                if let url = Self.fullDiskAccessURL {
                    openURL(url)
                }
            },
            onToggleSelection: {
                selection.toggle(item, entries: monitor.projectEntries[item] ?? [])
            }
        )
    }

    private func endSelection() {
        isSelecting = false
        isConfirmingSelection = false
        selection = DiskCleanupSelection()
    }

    private func detail(for item: DiskCleanupItem) -> String? {
        guard item == .downloads, let stale = monitor.staleDownloadsBytes, stale > 0 else {
            return nil
        }
        return String(localized: "\(MetricFormat.bytes(stale)) not opened in 30+ days")
    }
}
