import Foundation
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
            cpu: counters(container: 0, system: 0), memoryUsageBytes: 1_000, inactiveFileBytes: 300)
        #expect(ContainerUsage.memoryUsed(stats) == 700)
    }

    @Test func availableActionsFollowState() {
        #expect(ContainerAction.available(for: .running) == [.stop, .restart])
        #expect(ContainerAction.available(for: .exited) == [.start, .remove])
        #expect(ContainerAction.available(for: .paused).isEmpty)
    }

    @Test func onlyDestructiveActionsNeedConfirmation() {
        #expect(ContainerAction.remove.needsConfirmation)
        #expect(!ContainerAction.stop.needsConfirmation)
        #expect(ProfileAction.stop.needsConfirmation)
        #expect(!ProfileAction.start.needsConfirmation)
        #expect(ProfileAction.available(isRunning: true) == .stop)
        #expect(ProfileAction.available(isRunning: false) == .start)
    }

    @Test func onlyPublishedTCPPortsOpenInTheBrowser() {
        let tcp = ContainerPort(privatePort: 80, publicPort: 8080, protocolName: "tcp")
        let udp = ContainerPort(privatePort: 53, publicPort: 5353, protocolName: "udp")
        let unpublished = ContainerPort(privatePort: 33060, publicPort: nil, protocolName: "tcp")
        #expect(tcp.localURL == URL(string: "http://localhost:8080"))
        #expect(udp.localURL == nil)
        #expect(unpublished.localURL == nil)
    }
}
