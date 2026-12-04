import DevCenterCore
import SwiftUI

/// Composition root: the only place that creates monitors and their dependencies.
@main
struct DevCenterApp: App {
    @State private var systemMonitor: SystemMonitor
    @State private var containerMonitor: ContainerMonitor
    @AppStorage(SettingsKeys.pollingBaseSeconds) private var pollingBaseSeconds = PollingPlan.defaultBaseSeconds
    @AppStorage(SettingsKeys.alertCPUElevatedPercent) private var alertCPUElevatedPercent = AlertThresholds.defaultCPUElevatedPercent
    @AppStorage(SettingsKeys.alertCPUCriticalPercent) private var alertCPUCriticalPercent = AlertThresholds.defaultCPUCriticalPercent
    @AppStorage(SettingsKeys.alertWindowSeconds) private var alertWindowSeconds = AlertThresholds.defaultWindowSeconds
    @AppStorage(SettingsKeys.alertMemoryPressureRule) private var alertMemoryPressureRule = AlertThresholds.defaultMemoryPressureRule

    init() {
        let storedSeconds = UserDefaults.standard.object(forKey: SettingsKeys.pollingBaseSeconds) as? Int
        let plan = PollingPlan(baseSeconds: storedSeconds ?? PollingPlan.defaultBaseSeconds)
        let system = SystemMonitor(sampler: SystemSampler(), plan: plan)
        // Popover content does not exist until the first click, so live polling starts here.
        system.start()
        _systemMonitor = State(initialValue: system)
        _containerMonitor = State(initialValue: ContainerMonitor(runtime: ColimaDockerRuntime(), plan: plan))
    }

    var body: some Scene {
        MenuBarExtra {
            PopoverView()
                .environment(systemMonitor)
                .environment(containerMonitor)
        } label: {
            MenuBarIcon(level: systemMonitor.alertLevel(for: alertThresholds))
        }
        .menuBarExtraStyle(.window)
        .onChange(of: pollingBaseSeconds) { _, newSeconds in
            let plan = PollingPlan(baseSeconds: newSeconds)
            systemMonitor.setPollingPlan(plan)
            containerMonitor.setPollingPlan(plan)
        }

        Settings {
            SettingsView()
        }
    }

    private var alertThresholds: AlertThresholds {
        AlertThresholds(
            cpuElevatedPercent: alertCPUElevatedPercent,
            cpuCriticalPercent: alertCPUCriticalPercent,
            windowSeconds: alertWindowSeconds,
            baseIntervalSeconds: pollingBaseSeconds,
            memoryPressureRule: alertMemoryPressureRule
        )
    }
}
