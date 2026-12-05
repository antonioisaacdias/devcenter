import Foundation

/// Wraps the `colima` command-line tool.
struct ColimaCLI: Sendable {
    static let candidatePaths = ["/opt/homebrew/bin/colima", "/usr/local/bin/colima"]
    private static let timeout: Duration = .seconds(5)
    /// Booting the VM can take minutes on a cold start (image check, VM boot, Docker start).
    private static let startTimeout: Duration = .seconds(300)
    private static let stopTimeout: Duration = .seconds(120)
    private static let trimTimeout: Duration = .seconds(120)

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

    /// `colima start` leaves a daemon (limactl) running that inherits stdout, so the output
    /// is discarded: reading it would wait for the daemon instead of for colima.
    func perform(_ action: ProfileAction, on profile: ColimaProfile) async throws(ContainerRuntimeError) {
        guard let executableURL else {
            throw .colimaNotInstalled
        }
        let output: ProcessOutput
        do {
            output = try await runner.run(
                executableURL,
                arguments: Self.arguments(for: action, on: profile),
                timeout: Self.timeout(for: action),
                capturesOutput: false
            )
        } catch {
            throw Self.runtimeError(for: error)
        }
        guard output.exitCode == 0 else {
            throw .colimaFailed(exitCode: output.exitCode)
        }
    }

    func trimDisk(of profile: ColimaProfile) async throws(ContainerRuntimeError) {
        guard let executableURL else {
            throw .colimaNotInstalled
        }
        let output: ProcessOutput
        do {
            output = try await runner.run(
                executableURL,
                arguments: Self.trimArguments(for: profile),
                timeout: Self.trimTimeout,
                capturesOutput: false
            )
        } catch {
            throw Self.runtimeError(for: error)
        }
        guard output.exitCode == 0 else {
            throw .colimaFailed(exitCode: output.exitCode)
        }
    }

    static func trimArguments(for profile: ColimaProfile) -> [String] {
        ["ssh", "--profile", profile.name, "--", "sudo", "fstrim", "--all"]
    }

    static func arguments(for action: ProfileAction, on profile: ColimaProfile) -> [String] {
        [action.rawValue, "--profile", profile.name]
    }

    private static func timeout(for action: ProfileAction) -> Duration {
        switch action {
        case .start:
            return startTimeout
        case .stop:
            return stopTimeout
        }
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
