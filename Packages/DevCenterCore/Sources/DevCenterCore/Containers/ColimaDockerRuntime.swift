/// Real `ContainerRuntime`: Colima for profiles, Docker Engine API for containers.
public struct ColimaDockerRuntime: ContainerRuntime {
    private let colima: ColimaCLI

    public init() {
        colima = ColimaCLI()
    }

    public func listProfiles() async throws(ContainerRuntimeError) -> [ColimaProfile] {
        try await colima.listProfiles()
    }

    public func listContainers(in profile: ColimaProfile) async throws(ContainerRuntimeError) -> [Container] {
        try await dockerClient(for: profile).listContainers()
    }

    public func stats(for container: Container, in profile: ColimaProfile) async throws(ContainerRuntimeError)
        -> ContainerStats
    {
        try await dockerClient(for: profile).stats(containerID: container.id)
    }

    public func perform(
        _ action: ContainerAction,
        on container: Container,
        in profile: ColimaProfile
    ) async throws(ContainerRuntimeError) {
        try await dockerClient(for: profile).perform(action, containerID: container.id)
    }

    public func perform(_ action: ProfileAction, on profile: ColimaProfile) async throws(ContainerRuntimeError) {
        try await colima.perform(action, on: profile)
    }

    public func reclaimableBytes(in profile: ColimaProfile) async throws(ContainerRuntimeError) -> UInt64 {
        try await dockerClient(for: profile).reclaimableBytes()
    }

    public func prune(in profile: ColimaProfile) async throws(ContainerRuntimeError) {
        var pruneError: ContainerRuntimeError?
        do {
            try await dockerClient(for: profile).prune()
        } catch {
            pruneError = error
        }
        do {
            try await colima.trimDisk(of: profile)
        } catch {
            Log.diskCleanup.error(
                "Trimming the disk of \(profile.name, privacy: .public) failed: \(String(describing: error), privacy: .public)"
            )
        }
        if let pruneError {
            throw pruneError
        }
    }

    private func dockerClient(for profile: ColimaProfile) -> DockerClient {
        DockerClient(socketPath: colima.dockerSocketPath(for: profile))
    }
}
