import Testing

@testable import DevCenterCore

@MainActor
struct SystemMonitorTests {
    private func makeMonitor(rule: MemoryPressureRule = .warningAndCritical) -> SystemMonitor {
        SystemMonitor(
            sampler: SystemSampler(),
            plan: PollingPlan(baseSeconds: 1),
            alertThresholds: AlertThresholds(
                cpuElevatedPercent: 80,
                cpuCriticalPercent: 95,
                windowSeconds: 5,
                memoryPressureRule: rule
            )
        )
    }

    private func metrics(cpu: Double, pressure: MemoryPressure? = nil) -> LiveMetrics {
        LiveMetrics(
            cpu: CPUUsage(totalPercent: cpu, perCorePercent: [cpu]),
            memory: pressure.map {
                MemoryUsage(
                    totalBytes: 100, appBytes: 10, wiredBytes: 0, compressedBytes: 0, swapUsedBytes: 0, pressure: $0)
            },
            network: NetworkSnapshot(
                interfaceName: "en0",
                ipv4Address: nil,
                rate: NetworkRate(downloadBytesPerSecond: 5, uploadBytesPerSecond: 1)
            )
        )
    }

    @Test func applyAppendsToHistoriesAndCapsLength() {
        let monitor = makeMonitor()
        for _ in 0..<(History.length + 5) {
            monitor.apply(metrics(cpu: 10))
        }
        #expect(monitor.cpuHistory.count == History.length)
        #expect(monitor.downloadHistory.last == 5)
        #expect(monitor.uploadHistory.count == History.length)
    }

    @Test func alertLevelFollowsSustainedCPU() {
        let monitor = makeMonitor()
        for _ in 0..<5 {
            monitor.apply(metrics(cpu: 97))
        }
        #expect(monitor.alertLevel == .critical)
    }

    @Test func changingThresholdsRecomputesLevel() {
        let monitor = makeMonitor()
        monitor.apply(metrics(cpu: 10, pressure: .warning))
        #expect(monitor.alertLevel == .elevated)

        monitor.setAlertThresholds(
            AlertThresholds(
                cpuElevatedPercent: 80,
                cpuCriticalPercent: 95,
                windowSeconds: 5,
                memoryPressureRule: .criticalOnly
            ))
        #expect(monitor.alertLevel == .normal)
    }

    @Test func detailedTasksSurvivePlanChange() {
        let monitor = makeMonitor()
        monitor.setDetailedPolling(true)
        #expect(monitor.hasDetailedTasks)

        monitor.setPollingPlan(PollingPlan(baseSeconds: 2))
        #expect(monitor.hasDetailedTasks)

        monitor.setDetailedPolling(false)
        #expect(!monitor.hasDetailedTasks)
    }
}
