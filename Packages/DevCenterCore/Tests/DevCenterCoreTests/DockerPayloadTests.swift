import Foundation
import Testing
@testable import DevCenterCore

struct DockerPayloadTests {
    @Test func decodesContainerList() throws {
        let payloads = try JSONDecoder().decode(
            [ContainerSummaryPayload].self,
            from: try Fixture.data("containers.json")
        )
        let containers = payloads.map { $0.toContainer() }
        #expect(containers.count == 4)
        let running = try #require(containers.first { $0.state == .running })
        #expect(running.name == "mysql_server")
        #expect(running.image == "mysql:8.0")
        // IPv4 and IPv6 bindings of the same mapping collapse into one.
        #expect(running.ports.filter { $0.privatePort == 3306 }.count == 1)
    }

    @Test func decodesOneShotStats() throws {
        let payload = try JSONDecoder().decode(ContainerStatsPayload.self, from: try Fixture.data("stats-oneshot.json"))
        let stats = payload.toStats()
        #expect(stats.cpu.onlineCPUs == 4)
        #expect(stats.cpu.containerTotal > 0)
        #expect(stats.cpu.systemTotal > 0)
        #expect(stats.memoryUsageBytes > stats.inactiveFileBytes)
        #expect(stats.memoryLimitBytes > 0)
    }
}
