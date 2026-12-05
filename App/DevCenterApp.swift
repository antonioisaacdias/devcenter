import DevCenterCore
import SwiftUI

/// Composition root: the only place that creates monitors and their dependencies.
@main
struct DevCenterApp: App {
    @State private var systemMonitor: SystemMonitor
    @State private var containerMonitor: ContainerMonitor
    @State private var diskCleanupMonitor: DiskCleanupMonitor
    @AppStorage(SettingsKeys.pollingBaseSeconds) private var pollingBaseSeconds = PollingPlan.defaultBaseSeconds
    @AppStorage(SettingsKeys.alertCPUElevatedPercent) private var alertCPUElevatedPercent = AlertThresholds
        .defaultCPUElevatedPercent
    @AppStorage(SettingsKeys.alertCPUCriticalPercent) private var alertCPUCriticalPercent = AlertThresholds
        .defaultCPUCriticalPercent
    @AppStorage(SettingsKeys.alertWindowSeconds) private var alertWindowSeconds = AlertThresholds.defaultWindowSeconds
    @AppStorage(SettingsKeys.alertMemoryPressureRule) private var alertMemoryPressureRule = AlertThresholds
        .defaultMemoryPressureRule
    @AppStorage(SettingsKeys.diskCleanupProjectFolders) private var projectFolders = StoredSettings
        .defaultProjectFolders
    @AppStorage(SettingsKeys.diskCleanupIncludesNodeModules) private var includesNodeModules = false

    init() {
        let plan = StoredSettings.pollingPlan()
        let system = SystemMonitor(
            sampler: SystemSampler(), plan: plan, alertThresholds: StoredSettings.alertThresholds())
        // Popover content does not exist until the first click, so live polling starts here.
        system.start()
        _systemMonitor = State(initialValue: system)
        let runtime = ColimaDockerRuntime()
        _containerMonitor = State(initialValue: ContainerMonitor(runtime: runtime, plan: plan))
        _diskCleanupMonitor = State(
            initialValue: DiskCleanupMonitor(
                runtime: runtime,
                projectFolders: StoredSettings.projectFolderURLs(from: StoredSettings.projectFolders()),
                includesNodeModules: StoredSettings.includesNodeModules()
            ))
    }

    var body: some Scene {
        MenuBarExtra {
            PopoverView()
                .environment(systemMonitor)
                .environment(containerMonitor)
                .environment(diskCleanupMonitor)
        } label: {
            MenuBarIcon(level: systemMonitor.alertLevel)
        }
        .menuBarExtraStyle(.window)
        .onChange(of: pollingBaseSeconds) { _, newSeconds in
            let plan = PollingPlan(baseSeconds: newSeconds)
            systemMonitor.setPollingPlan(plan)
            containerMonitor.setPollingPlan(plan)
        }
        .onChange(of: alertThresholds) { _, newThresholds in
            systemMonitor.setAlertThresholds(newThresholds)
        }
        .onChange(of: projectFolders) {
            updateProjectSearch()
        }
        .onChange(of: includesNodeModules) {
            updateProjectSearch()
        }

        Settings {
            SettingsView()
        }
    }

    private func updateProjectSearch() {
        diskCleanupMonitor.setProjectSearch(
            folders: StoredSettings.projectFolderURLs(from: projectFolders),
            includesNodeModules: includesNodeModules
        )
    }

    private var alertThresholds: AlertThresholds {
        AlertThresholds(
            cpuElevatedPercent: alertCPUElevatedPercent,
            cpuCriticalPercent: alertCPUCriticalPercent,
            windowSeconds: alertWindowSeconds,
            memoryPressureRule: alertMemoryPressureRule
        )
    }
}
