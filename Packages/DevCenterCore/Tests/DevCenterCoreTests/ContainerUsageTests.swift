import Testing
@testable import DevCenterCore

struct ContainerUsageTests {
    private func counters(container: UInt64, system: UInt64, cpus: Int = 4) -> ContainerCPUCounters {
        ContainerCPUCounters(containerTotal: container, systemTotal: system, onlineCPUs: cpus)
    }

    @Test func firstReadingHasNoCPUPercent() {
        #expect(ContainerUsage.cpuPercent(previous: nil, current: counters(container: 1, system: 1)) == nil)
    }

    @Test func appliesDockerCLIFormula() {
        let percent = ContainerUsage.cpuPercent(
            previous: counters(container: 1_000, system: 10_000),
            current: counters(container: 1_500, system: 12_000)
        )
        // (500 / 2000) * 4 * 100
        #expect(percent == 100)
    }

    @Test func counterDecreaseAfterRestartHasNoCPUPercent() {
        let percent = ContainerUsage.cpuPercent(
            previous: counters(container: 5_000, system: 10_000),
            current: counters(container: 10, system: 11_000)
        )
        #expect(percent == nil)
    }

    @Test func memoryExcludesInactivePageCache() {
        let stats = ContainerStats(
            cpu: counters(container: 0, system: 0),
            memoryUsageBytes: 1_000,
            inactiveFileBytes: 300,
            memoryLimitBytes: 4_000
        )
        #expect(ContainerUsage.memoryUsed(stats) == 700)
    }

    @Test func availableActionsFollowState() {
        #expect(ContainerAction.available(for: .running) == [.stop, .restart])
        #expect(ContainerAction.available(for: .exited) == [.start])
        #expect(ContainerAction.available(for: .paused).isEmpty)
    }
}
