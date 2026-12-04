import Foundation
import os

/// Result of a finished child process.
struct ProcessOutput: Sendable {
    let exitCode: Int32
    let standardOutput: Data
}

enum ProcessRunnerError: Error, Sendable, Equatable {
    case launchFailed
    case timedOut
}

/// Runs a command-line tool off the cooperative thread pool and returns its output.
struct ProcessRunner: Sendable {
    /// GUI apps do not inherit the shell PATH; Homebrew tools (and the tools they call, such
    /// as `limactl`) need these folders.
    static let searchPath = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

    func run(
        _ executableURL: URL,
        arguments: [String],
        timeout: Duration
    ) async throws(ProcessRunnerError) -> ProcessOutput {
        let result = await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                continuation.resume(
                    returning: Self.runBlocking(executableURL, arguments: arguments, timeout: timeout)
                )
            }
        }
        return try result.get()
    }

    private static func runBlocking(
        _ executableURL: URL,
        arguments: [String],
        timeout: Duration
    ) -> Result<ProcessOutput, ProcessRunnerError> {
        let process = Process()
        process.executableURL = executableURL
        process.arguments = arguments
        // LC_ALL=C keeps number formats stable ("0.5", never "0,5").
        process.environment = ["PATH": searchPath, "LC_ALL": "C", "HOME": NSHomeDirectory()]
        let outputPipe = Pipe()
        process.standardOutput = outputPipe
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            return .failure(.launchFailed)
        }

        let watchdog = TimeoutWatchdog(processID: process.processIdentifier)
        watchdog.arm(after: timeout)
        let output = outputPipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        if watchdog.markFinished() {
            return .failure(.timedOut)
        }
        return .success(ProcessOutput(exitCode: process.terminationStatus, standardOutput: output))
    }
}

/// Kills a child process that runs past its deadline.
private final class TimeoutWatchdog: Sendable {
    private struct State {
        var isFinished = false
        var didTimeOut = false
    }

    private let processID: pid_t
    private let state = OSAllocatedUnfairLock(initialState: State())

    init(processID: pid_t) {
        self.processID = processID
    }

    func arm(after timeout: Duration) {
        let deadline = DispatchTime.now() + timeout.inSeconds
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: deadline) { [self] in
            state.withLock { current in
                // Checking `isFinished` under the lock prevents killing a reused PID.
                guard !current.isFinished else {
                    return
                }
                current.didTimeOut = true
                kill(processID, SIGTERM)
            }
        }
    }

    /// Marks the process as finished and returns whether the watchdog had to kill it.
    func markFinished() -> Bool {
        state.withLock { current in
            current.isFinished = true
            return current.didTimeOut
        }
    }
}
