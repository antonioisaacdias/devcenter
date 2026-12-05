import Testing

@testable import DevCenterCore

struct ColimaCLITests {
    @Test func parsesSingleProfile() throws {
        let profiles = try ColimaCLI.parseProfiles(try Fixture.text("colima-list.ndjson"))
        let profile = try #require(profiles.first)
        #expect(profiles.count == 1)
        #expect(profile.name == "default")
        #expect(profile.isRunning)
        #expect(profile.usesDocker)
        #expect(profile.memoryBytes == 4_294_967_296)
    }

    @Test func parsesOneProfilePerLine() throws {
        let profiles = try ColimaCLI.parseProfiles(try Fixture.text("colima-list-multiple.ndjson"))
        #expect(profiles.map(\.name) == ["default", "k8s"])
        #expect(profiles[1].isRunning == false)
        #expect(profiles[1].usesDocker == false)
    }

    @Test func invalidLineThrows() {
        #expect(throws: ContainerRuntimeError.invalidResponse) {
            try ColimaCLI.parseProfiles("not json\n")
        }
    }

    @Test func socketPathFollowsColimaHome() {
        let cli = ColimaCLI(environment: ["COLIMA_HOME": "/tmp/colima-home"])
        let profile = ColimaProfile(name: "work", isRunning: true, cpuCount: 2, memoryBytes: 0, runtime: "docker")
        #expect(cli.dockerSocketPath(for: profile) == "/tmp/colima-home/work/docker.sock")
    }

    @Test func profileActionsTargetTheProfile() {
        let profile = ColimaProfile(name: "work", isRunning: false, cpuCount: 2, memoryBytes: 0, runtime: "docker")
        #expect(ColimaCLI.arguments(for: .start, on: profile) == ["start", "--profile", "work"])
        #expect(ColimaCLI.arguments(for: .stop, on: profile) == ["stop", "--profile", "work"])
        #expect(ColimaCLI.trimArguments(for: profile) == ["ssh", "--profile", "work", "--", "sudo", "fstrim", "--all"])
    }
}
