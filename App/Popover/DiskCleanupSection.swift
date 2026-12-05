import DevCenterCore
import SwiftUI

struct DiskCleanupSection: View {
    private static let fullDiskAccessURL = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")

    @Environment(DiskCleanupMonitor.self) private var monitor
    @Environment(\.openURL) private var openURL
    @State private var isSelecting = false
    @State private var selectedItems: Set<DiskCleanupItem> = []
    @State private var selectedEntryIDs: Set<DiskCleanupEntry.ID> = []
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
                        selectedIDs: isSelecting ? selectedEntryIDs : nil,
                        onClean: { entry in
                            monitor.clean(entry, of: item)
                        },
                        onToggleSelection: { entry in
                            toggle(entry)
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
        let count = selectedItems.count + selectedEntryIDs.count
        let size = MetricFormat.bytes(selectedBytes)
        if isConfirmingSelection {
            ConfirmationBar(
                message: "Delete \(count) items (\(size))?",
                confirmTitle: "Delete",
                onConfirm: {
                    deleteSelection()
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

    private var selectedBytes: UInt64 {
        let itemBytes = selectedItems.reduce(UInt64(0)) { total, item in
            guard case .measured(let bytes) = monitor.states[item] else {
                return total
            }
            return total + bytes
        }
        let entryBytes = monitor.projectEntries.values.joined()
            .filter { selectedEntryIDs.contains($0.id) }
            .reduce(UInt64(0)) { $0 + $1.bytes }
        return itemBytes + entryBytes
    }

    private func row(_ item: DiskCleanupItem) -> some View {
        DiskCleanupRow(
            title: item.title,
            hint: item.hint,
            detail: detail(for: item),
            state: monitor.states[item] ?? .measuring,
            isIncomplete: monitor.incompleteItems.contains(item),
            isCleanable: item.isCleanable,
            selection: isSelecting ? mark(for: item) : nil,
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
                toggle(item)
            }
        )
    }

    private func mark(for item: DiskCleanupItem) -> SelectionMark {
        guard item.isPerProject else {
            return selectedItems.contains(item) ? .on : .off
        }
        let entryIDs = (monitor.projectEntries[item] ?? []).map(\.id)
        let selectedCount = entryIDs.filter { selectedEntryIDs.contains($0) }.count
        if selectedCount == 0 {
            return .off
        }
        if selectedCount == entryIDs.count {
            return .on
        }
        return .partial
    }

    private func toggle(_ item: DiskCleanupItem) {
        guard item.isPerProject else {
            if selectedItems.contains(item) {
                selectedItems.remove(item)
            } else {
                selectedItems.insert(item)
            }
            return
        }
        let entryIDs = Set((monitor.projectEntries[item] ?? []).map(\.id))
        if mark(for: item) == .on {
            selectedEntryIDs.subtract(entryIDs)
        } else {
            selectedEntryIDs.formUnion(entryIDs)
        }
    }

    private func toggle(_ entry: DiskCleanupEntry) {
        if selectedEntryIDs.contains(entry.id) {
            selectedEntryIDs.remove(entry.id)
        } else {
            selectedEntryIDs.insert(entry.id)
        }
    }

    private func deleteSelection() {
        var items = DiskCleanupItem.allCases.filter { selectedItems.contains($0) }
        var entries: [DiskCleanupItem: [DiskCleanupEntry]] = [:]
        for item in DiskCleanupItem.allCases where item.isPerProject {
            switch mark(for: item) {
            case .on:
                items.append(item)
            case .partial:
                entries[item] = (monitor.projectEntries[item] ?? []).filter { selectedEntryIDs.contains($0.id) }
            case .off:
                break
            }
        }
        monitor.clean(items: items, entries: entries)
        endSelection()
    }

    private func endSelection() {
        isSelecting = false
        isConfirmingSelection = false
        selectedItems = []
        selectedEntryIDs = []
    }

    private func detail(for item: DiskCleanupItem) -> String? {
        guard item == .downloads, let stale = monitor.staleDownloadsBytes, stale > 0 else {
            return nil
        }
        return String(localized: "\(MetricFormat.bytes(stale)) not opened in 30+ days")
    }
}
