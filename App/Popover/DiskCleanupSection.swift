import DevCenterCore
import SwiftUI

struct DiskCleanupSection: View {
    private static let fullDiskAccessURL = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")

    @Environment(DiskCleanupMonitor.self) private var monitor
    @Environment(\.openURL) private var openURL

    var body: some View {
        SectionCard {
            HStack {
                Text("Disk cleanup")
                    .font(.headline)
                Spacer()
                if monitor.hasAnalyzed, !monitor.isBusy {
                    Text(MetricFormat.bytes(monitor.reclaimableBytes))
                        .font(.headline.monospacedDigit())
                        .hoverHint("Can be freed")
                }
                Button(analyzeTitle) {
                    monitor.analyze()
                }
                .controlSize(.small)
                .disabled(monitor.isBusy)
            }
            ForEach(visibleItems, id: \.self) { item in
                row(item)
                if let entries = monitor.projectEntries[item], !entries.isEmpty {
                    ProjectCacheList(entries: entries, cleaningIDs: monitor.cleaningEntryIDs) { entry in
                        monitor.clean(entry, of: item)
                    }
                }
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
            }
        )
    }

    private func detail(for item: DiskCleanupItem) -> String? {
        guard item == .downloads, let stale = monitor.staleDownloadsBytes, stale > 0 else {
            return nil
        }
        return String(localized: "\(MetricFormat.bytes(stale)) not opened in 30+ days")
    }
}
