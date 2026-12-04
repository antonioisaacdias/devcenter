import Foundation

/// Wraps the `colima` command-line tool.
struct ColimaCLI: Sendable {
    static let candidatePaths = ["/opt/homebrew/bin/colima", "/usr/local/bin/colima"]
    private static let timeout: Duration = .seconds(5)

    let colimaHome: URL
    private let runner = ProcessRunner()

    init(environment: [String: String] = ProcessInfo.processInfo.environment) {
        colimaHome = Self.homeDirectory(environment: environment)
    }

    /// Looked up on every call so installing Colima while the app runs is picked up.
    private var executableURL: URL? {
        let fileManager = FileManager.default
        let foundPath = Self.candidatePaths.first { fileManager.isExecutableFile(atPath: $0) }
        return foundPath.map { URL(fileURLWithPath: $0) }
    }

    func listProfiles() async throws(ContainerRuntimeError) -> [ColimaProfile] {
        guard let executableURL else {
            throw .colimaNotInstalled
        }
        let output: ProcessOutput
        do {
            output = try await runner.run(executableURL, arguments: ["list", "--json"], timeout: Self.timeout)
        } catch {
            throw Self.runtimeError(for: error)
        }
        guard output.exitCode == 0 else {
            throw .colimaFailed(exitCode: output.exitCode)
        }
        return try Self.parseProfiles(String(decoding: output.standardOutput, as: UTF8.self))
    }

    func dockerSocketPath(for profile: ColimaProfile) -> String {
        colimaHome.appendingPathComponent(profile.name).appendingPathComponent("docker.sock").path
    }

    /// `colima list --json` prints one JSON object per line (NDJSON), not an array.
    static func parseProfiles(_ output: String) throws(ContainerRuntimeError) -> [ColimaProfile] {
        let decoder = JSONDecoder()
        var profiles: [ColimaProfile] = []
        for line in output.split(separator: "\n") where !line.trimmingCharacters(in: .whitespaces).isEmpty {
            do {
                let payload = try decoder.decode(ColimaProfilePayload.self, from: Data(line.utf8))
                profiles.append(payload.toProfile())
            } catch {
                throw .invalidResponse
            }
        }
        return profiles
    }

    private static func runtimeError(for error: ProcessRunnerError) -> ContainerRuntimeError {
        switch error {
        case .timedOut:
            return .colimaTimedOut
        case .launchFailed:
            return .colimaNotInstalled
        }
    }

    private static func homeDirectory(environment: [String: String]) -> URL {
        if let customHome = environment["COLIMA_HOME"], !customHome.isEmpty {
            return URL(fileURLWithPath: customHome)
        }
        return URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(".colima")
    }
}

private struct ColimaProfilePayload: Decodable {
    let name: String
    let status: String
    let cpus: Int
    let memory: UInt64
    let runtime: String

    func toProfile() -> ColimaProfile {
        ColimaProfile(
            name: name,
            isRunning: status == "Running",
            cpuCount: cpus,
            memoryBytes: memory,
            runtime: runtime
        )
    }
}
