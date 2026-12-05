import DevCenterCore
import SwiftUI
import os

/// Root of the menu bar window. Reads the monitors and hands plain values to each section.
struct PopoverView: View {
    private static let width: CGFloat = 360
    private static let maxHeight: CGFloat = 720
    private static let logger = Logger(subsystem: Log.subsystem, category: "Popover")

    @Environment(SystemMonitor.self) private var systemMonitor
    @Environment(ContainerMonitor.self) private var containerMonitor
    @State private var contentHeight: CGFloat = 0
    @State private var isVisible = false

    var body: some View {
        ScrollView {
            sections
                .padding(10)
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.height
                } action: { height in
                    contentHeight = height
                }
        }
        .frame(width: Self.width, height: min(max(contentHeight, 1), Self.maxHeight))
        .hoverHintHost()
        .environment(\.isHoverHintEnabled, isVisible)
        .background(
            PopoverVisibilityReader { isVisible in
                Self.logger.info("Popover visible: \(isVisible, privacy: .public)")
                self.isVisible = isVisible
                systemMonitor.setDetailedPolling(isVisible)
                containerMonitor.setPolling(isVisible)
            }
        )
    }

    private var sections: some View {
        VStack(alignment: .leading, spacing: 8) {
            CPUSection(usage: systemMonitor.cpu, history: systemMonitor.cpuHistory)
            MemorySection(usage: systemMonitor.memory)
            NetworkSection(
                snapshot: systemMonitor.network,
                downloadHistory: systemMonitor.downloadHistory,
                uploadHistory: systemMonitor.uploadHistory
            )
            TopProcessesSection(topProcesses: systemMonitor.topProcesses)
            SystemInfoSection(info: systemMonitor.systemInfo)
            DiskCleanupSection()
            ContainersSection()
            FooterBar()
                .padding(.horizontal, 4)
        }
    }
}
