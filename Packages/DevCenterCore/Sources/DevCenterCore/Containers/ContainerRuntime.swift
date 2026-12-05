/// Failures at the container runtime boundary. The App turns each case into localized text.
public enum ContainerRuntimeError: Error, Sendable, Equatable {
    case colimaNotInstalled
    case colimaTimedOut
    case colimaFailed(exitCode: Int32)
    case dockerUnreachable
    case dockerRejected(statusCode: Int, message: String)
    case invalidResponse
}

/// Lists and controls containers.
///
/// Why a protocol: it is the boundary to external IO (a child process and a Unix socket),
/// `ContainerMonitor` tests replace it with a fake, disk cleanup measures and prunes Docker here, and v2 adds logs, inspect and exec.
public protocol ContainerRuntime: Sendable {
    func listProfiles() async throws(ContainerRuntimeError) -> [ColimaProfile]
    func listContainers(in profile: ColimaProfile) async throws(ContainerRuntimeError) -> [Container]
    func stats(for container: Container, in profile: ColimaProfile) async throws(ContainerRuntimeError)
        -> ContainerStats
    func perform(_ action: ContainerAction, on container: Container, in profile: ColimaProfile)
        async throws(ContainerRuntimeError)
    func perform(_ action: ProfileAction, on profile: ColimaProfile) async throws(ContainerRuntimeError)
    func reclaimableBytes(in profile: ColimaProfile) async throws(ContainerRuntimeError) -> UInt64
    func prune(in profile: ColimaProfile) async throws(ContainerRuntimeError)
}
