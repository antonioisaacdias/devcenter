import Testing

@testable import DevCenterCore

struct ProcessSamplerTests {
    @Test func parsesRealPsOutput() throws {
        let processes = TopProcesses.parse(psOutput: try Fixture.text("ps-output.txt"))
        #expect(processes.count > 30)
        let launchd = try #require(processes.first { $0.id == 1 })
        #expect(launchd.name == "launchd")
        #expect(launchd.residentBytes > 0)
    }

    @Test func keepsSpacesInProcessNames() throws {
        let processes = TopProcesses.parse(psOutput: try Fixture.text("ps-output.txt"))
        let helper = try #require(processes.first { $0.id == 812 })
        #expect(helper.name == "Google Chrome Helper (Renderer)")
        #expect(helper.cpuPercent == 12.5)
        #expect(helper.residentBytes == 204_800 * 1024)
    }

    @Test func skipsMalformedLines() {
        #expect(TopProcesses.parse(psOutput: "garbage\n  12 abc 10 /bin/x\n").isEmpty)
    }

    @Test func topSortsDescendingAndLimits() {
        let processes = [
            ProcessUsage(id: 1, name: "a", cpuPercent: 1, residentBytes: 300),
            ProcessUsage(id: 2, name: "b", cpuPercent: 9, residentBytes: 100),
            ProcessUsage(id: 3, name: "c", cpuPercent: 5, residentBytes: 200),
        ]
        let top = TopProcesses.top(from: processes, limit: 2)
        #expect(top.byCPU.map(\.id) == [2, 3])
        #expect(top.byMemory.map(\.id) == [1, 3])
    }
}
