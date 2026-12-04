import Testing
@testable import DevCenterCore

@MainActor
struct SystemMonitorTests {
    @Test func applyAppendsToHistoriesAndCapsLength() {
        let monitor = SystemMonitor(sampler: SystemSampler(), plan: PollingPlan(baseSeconds: 1))
        let metrics = LiveMetrics(
            cpu: CPUUsage(totalPercent: 10, perCorePercent: [10]),
            memory: nil,
            network: NetworkSnapshot(
                interfaceName: "en0",
                ipv4Address: nil,
                rate: NetworkRate(downloadBytesPerSecond: 5, uploadBytesPerSecond: 1)
            )
        )
        for _ in 0..<(History.length + 5) {
            monitor.apply(metrics)
        }
        #expect(monitor.cpuHistory.count == History.length)
        #expect(monitor.downloadHistory.last == 5)
        #expect(monitor.uploadHistory.count == History.length)
    }
}
