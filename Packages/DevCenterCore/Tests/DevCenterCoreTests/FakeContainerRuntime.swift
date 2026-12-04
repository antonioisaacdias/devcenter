@testable import DevCenterCore

/// Test double for `ContainerRuntime` with scripted results.
actor FakeContainerRuntime: ContainerRuntime {
    var profilesResult: Result<[ColimaProfile], ContainerRuntimeError> = .success([])
    var containersResult: Result<[Container], ContainerRuntimeError> = .success([])
    var statsByContainerID: [String: ContainerStats] = [:]
    var actionResult: Result<Void, ContainerRuntimeError> = .success(())
    private(set) var performedActions: [ContainerAction] = []

    func setProfiles(_ result: Result<[ColimaProfile], ContainerRuntimeError>) {
        profilesResult = result
    }

    func setContainers(_ result: Result<[Container], ContainerRuntimeError>) {
        containersResult = result
    }

    func setStats(_ stats: ContainerStats, for containerID: String) {
        statsByContainerID[containerID] = stats
    }

    func setActionResult(_ result: Result<Void, ContainerRuntimeError>) {
        actionResult = result
    }

    func listProfiles() async throws(ContainerRuntimeError) -> [ColimaProfile] {
        try profilesResult.get()
    }

    func listContainers(in profile: ColimaProfile) async throws(ContainerRuntimeError) -> [Container] {
        try containersResult.get()
    }

    func stats(for container: Container, in profile: ColimaProfile) async throws(ContainerRuntimeError) -> ContainerStats {
        guard let stats = statsByContainerID[container.id] else {
            throw .dockerUnreachable
        }
        return stats
    }

    func perform(_ action: ContainerAction, on container: Container, in profile: ColimaProfile) async throws(ContainerRuntimeError) {
        performedActions.append(action)
        try actionResult.get()
    }
}
