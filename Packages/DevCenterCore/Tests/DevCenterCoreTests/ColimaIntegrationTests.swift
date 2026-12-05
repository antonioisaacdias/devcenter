import Foundation
import Testing

@testable import DevCenterCore

/// Talks to the real Colima/Docker. Run with `DEVCENTER_INTEGRATION=1 swift test`.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["DEVCENTER_INTEGRATION"] == "1"))
struct ColimaIntegrationTests {
    @Test func listsProfilesAndContainers() async throws {
        let runtime = ColimaDockerRuntime()
        let profiles = try await runtime.listProfiles()
        let running = try #require(profiles.first { $0.isRunning && $0.usesDocker })
        let containers = try await runtime.listContainers(in: running)
        print("integration:", running.name, containers.map(\.name))
        if let active = containers.first(where: { $0.state == .running }) {
            let stats = try await runtime.stats(for: active, in: running)
            #expect(stats.cpu.systemTotal > 0)
        }
    }
}
