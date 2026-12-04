import Foundation
import Testing

@testable import DevCenterCore

extension Tag {
    @Tag static var smoke: Self
}

/// Reads the real machine once and checks that values are plausible.
@Suite(.tags(.smoke))
struct SystemSamplerSmokeTests {
    @Test func liveMetricsArePlausible() async throws {
        let sampler = SystemSampler()
        _ = await sampler.sampleLiveMetrics()
        try await Task.sleep(for: .milliseconds(500))
        let metrics = await sampler.sampleLiveMetrics()

        let cpu = try #require(metrics.cpu)
        #expect((0...100).contains(cpu.totalPercent))
        #expect(!cpu.perCorePercent.isEmpty)

        let memory = try #require(metrics.memory)
        #expect(memory.usedBytes <= memory.totalBytes)
        #expect(memory.usedBytes > 0)

        if let network = metrics.network {
            #expect(!network.interfaceName.isEmpty)
            #expect(network.rate != nil)
        }
    }

    @Test func systemInfoIsPlausible() async throws {
        let info = await SystemSampler().sampleSystemInfo()
        let disk = try #require(info.disk)
        #expect(disk.usedBytes <= disk.totalBytes)
        if let temperature = info.cpuTemperatureCelsius {
            #expect((10...120).contains(temperature))
        }
        let load = try #require(info.load)
        #expect(load.oneMinute >= 0)
        let bootDate = try #require(info.bootDate)
        #expect(bootDate < Date())
    }

    @Test func topProcessesListsRootProcesses() async throws {
        let top = try #require(await SystemSampler().sampleTopProcesses())
        #expect(top.byCPU.count == ProcessSampler.rowLimit)
        #expect(top.byMemory.count == ProcessSampler.rowLimit)
    }
}
