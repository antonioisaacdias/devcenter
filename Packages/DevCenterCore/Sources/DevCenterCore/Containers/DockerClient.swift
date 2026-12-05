import Foundation

/// Docker Engine API calls over one daemon socket. Paths are unversioned on purpose:
/// every endpoint used here is stable across API 1.40+.
struct DockerClient: Sendable {
    static let pollingTimeout: Duration = .seconds(2)
    /// `stop` waits for the container's own stop timeout (10 s by default).
    static let actionTimeout: Duration = .seconds(30)
    static let diskTimeout: Duration = .seconds(120)
    private static let pruneAllUnusedImagesPath = "/images/prune?filters=%7B%22dangling%22%3A%5B%22false%22%5D%7D"

    private let http: UnixSocketHTTPClient

    init(socketPath: String) {
        http = UnixSocketHTTPClient(socketPath: socketPath)
    }

    func listContainers() async throws(ContainerRuntimeError) -> [Container] {
        let response = try await send("GET", "/containers/json?all=1", timeout: Self.pollingTimeout)
        let payloads = try decode([ContainerSummaryPayload].self, from: response)
        return payloads.map { $0.toContainer() }
    }

    func stats(containerID: String) async throws(ContainerRuntimeError) -> ContainerStats {
        let path = "/containers/\(containerID)/stats?stream=false&one-shot=true"
        let response = try await send("GET", path, timeout: Self.pollingTimeout)
        return try decode(ContainerStatsPayload.self, from: response).toStats()
    }

    /// 204 means done; 304 means the container was already in that state, also fine.
    /// Remove is sent without `force`, so Docker refuses (409) to delete a running container.
    func perform(_ action: ContainerAction, containerID: String) async throws(ContainerRuntimeError) {
        switch action {
        case .remove:
            _ = try await send("DELETE", "/containers/\(containerID)", timeout: Self.actionTimeout)
        case .start, .stop, .restart:
            let path = "/containers/\(containerID)/\(action.rawValue)"
            _ = try await send("POST", path, timeout: Self.actionTimeout, acceptedStatusCodes: [304])
        }
    }

    func reclaimableBytes() async throws(ContainerRuntimeError) -> UInt64 {
        let response = try await send("GET", "/system/df", timeout: Self.diskTimeout)
        return try decode(DockerDiskUsagePayload.self, from: response).reclaimableBytes
    }

    func prune() async throws(ContainerRuntimeError) {
        _ = try await send("POST", Self.pruneAllUnusedImagesPath, timeout: Self.diskTimeout)
        _ = try await send("POST", "/build/prune", timeout: Self.diskTimeout)
        _ = try await send("POST", "/volumes/prune", timeout: Self.diskTimeout)
    }

    private func send(
        _ method: String,
        _ path: String,
        timeout: Duration,
        acceptedStatusCodes: Set<Int> = []
    ) async throws(ContainerRuntimeError) -> HTTPResponse {
        let response: HTTPResponse
        do {
            response = try await http.send(HTTPRequest(method: method, path: path), timeout: timeout)
        } catch {
            throw Self.runtimeError(for: error)
        }
        guard response.isSuccess || acceptedStatusCodes.contains(response.statusCode) else {
            let message = (try? JSONDecoder().decode(DockerErrorPayload.self, from: response.body).message) ?? ""
            throw .dockerRejected(statusCode: response.statusCode, message: message)
        }
        return response
    }

    private func decode<T: Decodable>(_ type: T.Type, from response: HTTPResponse) throws(ContainerRuntimeError) -> T {
        do {
            return try JSONDecoder().decode(type, from: response.body)
        } catch {
            throw .invalidResponse
        }
    }

    private static func runtimeError(for error: SocketHTTPError) -> ContainerRuntimeError {
        switch error {
        case .connectFailed, .timedOut:
            return .dockerUnreachable
        case .malformedResponse:
            return .invalidResponse
        }
    }
}
