@testable import DevCenterCore

/// Test double for `ContainerRuntime` with scripted results.
actor FakeContainerRuntime: ContainerRuntime {
    var profilesResult: Result<[ColimaProfile], ContainerRuntimeError> = .success([])
    var containersResult: Result<[Container], ContainerRuntimeError> = .success([])
    var statsByContainerID: [String: ContainerStats] = [:]
    var actionResult: Result<Void, ContainerRuntimeError> = .success(())
    private(set) var performedActions: [ContainerAction] = []
    private(set) var performedProfileActions: [ProfileAction] = []
    var reclaimableResult: Result<UInt64, ContainerRuntimeError> = .success(0)
    private(set) var prunedProfiles: [String] = []
    var reclaimableAfterPrune: Result<UInt64, ContainerRuntimeError> = .success(0)
    /// When set, `perform` waits here until `releaseAction()` is called.
    private var isHoldingActions = false
    private var heldAction: CheckedContinuation<Void, Never>?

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

    func setReclaimable(_ result: Result<UInt64, ContainerRuntimeError>) {
        reclaimableResult = result
    }

    func setReclaimableAfterPrune(_ result: Result<UInt64, ContainerRuntimeError>) {
        reclaimableAfterPrune = result
    }

    func holdActions() {
        isHoldingActions = true
    }

    var hasHeldAction: Bool {
        heldAction != nil
    }

    func releaseAction() {
        heldAction?.resume()
        heldAction = nil
    }

    func listProfiles() async throws(ContainerRuntimeError) -> [ColimaProfile] {
        try profilesResult.get()
    }

    func listContainers(in profile: ColimaProfile) async throws(ContainerRuntimeError) -> [Container] {
        try containersResult.get()
    }

    func stats(for container: Container, in profile: ColimaProfile) async throws(ContainerRuntimeError)
        -> ContainerStats
    {
        guard let stats = statsByContainerID[container.id] else {
            throw .dockerUnreachable
        }
        return stats
    }

    func perform(_ action: ContainerAction, on container: Container, in profile: ColimaProfile)
        async throws(ContainerRuntimeError)
    {
        performedActions.append(action)
        if isHoldingActions {
            await withCheckedContinuation { heldAction = $0 }
        }
        try actionResult.get()
    }

    func perform(_ action: ProfileAction, on profile: ColimaProfile) async throws(ContainerRuntimeError) {
        performedProfileActions.append(action)
        try actionResult.get()
    }

    func reclaimableBytes(in profile: ColimaProfile) async throws(ContainerRuntimeError) -> UInt64 {
        try reclaimableResult.get()
    }

    func prune(in profile: ColimaProfile) async throws(ContainerRuntimeError) {
        prunedProfiles.append(profile.name)
        reclaimableResult = reclaimableAfterPrune
    }
}
