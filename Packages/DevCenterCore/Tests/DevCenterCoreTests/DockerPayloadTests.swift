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
    }

    @Test func missingOnlineCPUsFallsBackToPerCPUList() throws {
        let json = #"""
            {"cpu_stats": {"cpu_usage": {"total_usage": 10, "percpu_usage": [5, 5, 0]}, "system_cpu_usage": 100, "online_cpus": 0},
             "memory_stats": {}}
            """#
        let payload = try JSONDecoder().decode(ContainerStatsPayload.self, from: Data(json.utf8))
        #expect(payload.toStats().cpu.onlineCPUs == 3)
    }

    @Test func missingCPUCountsFallBackToOne() throws {
        let json = #"""
            {"cpu_stats": {"cpu_usage": {"total_usage": 10}}, "memory_stats": {}}
            """#
        let payload = try JSONDecoder().decode(ContainerStatsPayload.self, from: Data(json.utf8))
        #expect(payload.toStats().cpu.onlineCPUs == 1)
    }
}

struct DockerDiskUsagePayloadTests {
    @Test func reclaimableCountsUnusedImagesAnonymousVolumesAndIdleBuildCache() throws {
        let payload = try JSONDecoder().decode(DockerDiskUsagePayload.self, from: try Fixture.data("system-df.json"))
        #expect(payload.reclaimableBytes == 400 + 50 + 40 + 30)
    }

    @Test func volumePruneOnlyTargetsAnonymousVolumes() throws {
        let volumePath = try #require(DockerClient.prunePaths.first { $0.hasPrefix("/volumes/prune") })
        #expect(volumePath.removingPercentEncoding?.contains(DockerDiskUsagePayload.anonymousVolumeLabel) == true)
    }

    @Test func missingSectionsCountAsEmpty() throws {
        let payload = try JSONDecoder().decode(DockerDiskUsagePayload.self, from: Data("{}".utf8))
        #expect(payload.reclaimableBytes == 0)
    }
}
