import Testing
@testable import DevCenterCore

@MainActor
struct ContainerMonitorTests {
    private let profile = ColimaProfile(name: "default", isRunning: true, cpuCount: 4, memoryBytes: 0, diskBytes: 0, runtime: "docker")
    private let container = Container(id: "abc", name: "db", image: "mysql", state: .running, statusText: "Up", ports: [])

    private func makeMonitor(_ runtime: FakeContainerRuntime) -> ContainerMonitor {
        ContainerMonitor(runtime: runtime, plan: PollingPlan(baseSeconds: 1))
    }

    private func stats(container total: UInt64, system: UInt64) -> ContainerStats {
        ContainerStats(
            cpu: ContainerCPUCounters(containerTotal: total, systemTotal: system, onlineCPUs: 1),
            memoryUsageBytes: 100,
            inactiveFileBytes: 0,
            memoryLimitBytes: 1_000
        )
    }

    @Test func reportsColimaNotInstalled() async {
        let runtime = FakeContainerRuntime()
        await runtime.setProfiles(.failure(.colimaNotInstalled))
        let monitor = makeMonitor(runtime)
        await monitor.refreshContainers()
        #expect(monitor.state == .colimaNotInstalled)
    }

    @Test func loadsContainersOfRunningDockerProfiles() async {
        let runtime = FakeContainerRuntime()
        let stopped = ColimaProfile(name: "other", isRunning: false, cpuCount: 2, memoryBytes: 0, diskBytes: 0, runtime: "docker")
        let containerd = ColimaProfile(name: "k8s", isRunning: true, cpuCount: 2, memoryBytes: 0, diskBytes: 0, runtime: "containerd")
        await runtime.setProfiles(.success([profile, stopped, containerd]))
        await runtime.setContainers(.success([container]))
        let monitor = makeMonitor(runtime)
        await monitor.refreshContainers()
        #expect(monitor.state == .loaded([
            ProfileContainers(profile: profile, containers: [container], refreshError: nil),
            ProfileContainers(profile: stopped, containers: [], refreshError: nil),
        ]))
    }

    @Test func keepsLastKnownListWhenDockerFails() async {
        let runtime = FakeContainerRuntime()
        await runtime.setProfiles(.success([profile]))
        await runtime.setContainers(.success([container]))
        let monitor = makeMonitor(runtime)
        await monitor.refreshContainers()

        await runtime.setContainers(.failure(.dockerUnreachable))
        await monitor.refreshContainers()

        #expect(monitor.state == .loaded([
            ProfileContainers(profile: profile, containers: [container], refreshError: .dockerUnreachable),
        ]))
    }

    @Test func profileFailureWithoutEarlierListIsUnavailable() async {
        let runtime = FakeContainerRuntime()
        await runtime.setProfiles(.failure(.colimaFailed(exitCode: 1)))
        let monitor = makeMonitor(runtime)
        await monitor.refreshContainers()
        #expect(monitor.state == .unavailable(.colimaFailed(exitCode: 1)))
    }

    @Test func cpuPercentNeedsTwoReadings() async {
        let runtime = FakeContainerRuntime()
        await runtime.setProfiles(.success([profile]))
        await runtime.setContainers(.success([container]))
        await runtime.setStats(stats(container: 0, system: 0), for: "abc")
        let monitor = makeMonitor(runtime)
        await monitor.refreshContainers()

        await monitor.refreshStats()
        #expect(monitor.usageByContainerID["abc"]?.cpuPercent == nil)

        await runtime.setStats(stats(container: 50, system: 100), for: "abc")
        await monitor.refreshStats()
        #expect(monitor.usageByContainerID["abc"]?.cpuPercent == 50)
    }

    @Test func forgetsUsageOfRemovedContainers() async {
        let runtime = FakeContainerRuntime()
        await runtime.setProfiles(.success([profile]))
        await runtime.setContainers(.success([container]))
        await runtime.setStats(stats(container: 0, system: 0), for: "abc")
        let monitor = makeMonitor(runtime)
        await monitor.refreshContainers()
        await monitor.refreshStats()
        #expect(monitor.usageByContainerID["abc"] != nil)

        await runtime.setContainers(.success([]))
        await monitor.refreshContainers()
        #expect(monitor.usageByContainerID.isEmpty)
    }

    @Test func failedActionIsReportedAndSuccessClearsIt() async {
        let runtime = FakeContainerRuntime()
        await runtime.setProfiles(.success([profile]))
        await runtime.setContainers(.success([container]))
        await runtime.setActionResult(.failure(.dockerRejected(statusCode: 500, message: "boom")))
        let monitor = makeMonitor(runtime)
        await monitor.refreshContainers()

        await monitor.performAndRefresh(.stop, on: container, in: profile)
        #expect(monitor.actionStates["abc"] == .failed(.dockerRejected(statusCode: 500, message: "boom")))

        await runtime.setActionResult(.success(()))
        await monitor.performAndRefresh(.stop, on: container, in: profile)
        #expect(monitor.actionStates["abc"] == nil)
        #expect(await runtime.performedActions == [.stop, .stop])
    }
}
