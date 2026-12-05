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
    /// Time between SIGTERM and SIGKILL for a process that ran past its deadline.
    private static let killGracePeriod: Duration = .seconds(2)

    /// - Parameter capturesOutput: `false` discards stdout, for tools that leave background
    ///   daemons holding the pipe open; `standardOutput` is then empty.
    func run(
        _ executableURL: URL,
        arguments: [String],
        timeout: Duration,
        capturesOutput: Bool = true
    ) async throws(ProcessRunnerError) -> ProcessOutput {
        let result = await withCheckedContinuation { continuation in
            let run = ProcessRun(continuation: continuation)
            DispatchQueue.global(qos: .utility).async {
                Self.runBlocking(
                    executableURL, arguments: arguments, timeout: timeout, capturesOutput: capturesOutput, run: run)
            }
        }
        return try result.get()
    }

    private static func runBlocking(
        _ executableURL: URL,
        arguments: [String],
        timeout: Duration,
        capturesOutput: Bool,
        run: ProcessRun
    ) {
        let process = Process()
        process.executableURL = executableURL
        process.arguments = arguments
        // LC_ALL=C keeps number formats stable ("0.5", never "0,5").
        process.environment = ["PATH": searchPath, "LC_ALL": "C", "HOME": NSHomeDirectory()]
        let outputPipe = Pipe()
        process.standardOutput = capturesOutput ? outputPipe : FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            Log.process.error("Launch failed: \(executableURL.path, privacy: .public)")
            run.finish(.failure(.launchFailed))
            return
        }

        let processID = process.processIdentifier
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + timeout.inSeconds) {
            guard run.expire() else {
                return
            }
            Log.process.error("Timed out: \(executableURL.lastPathComponent, privacy: .public)")
            kill(processID, SIGTERM)
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + killGracePeriod.inSeconds) {
                if run.isRunning {
                    kill(processID, SIGKILL)
                }
            }
        }

        // A grandchild that inherited the pipe (colima starts limactl) can keep this read
        // blocked after a timeout. The caller has already been resumed by then, so only this
        // utility thread waits.
        var output = Data()
        if capturesOutput {
            output = outputPipe.fileHandleForReading.readDataToEndOfFile()
        }
        process.waitUntilExit()
        run.markExited()
        run.finish(.success(ProcessOutput(exitCode: process.terminationStatus, standardOutput: output)))
    }
}

/// State of one child process shared between the reader thread and the deadline timer.
/// The caller is resumed exactly once: by the exit or by the timeout, whichever comes first.
private final class ProcessRun: Sendable {
    private struct State: Sendable {
        var continuation: CheckedContinuation<Result<ProcessOutput, ProcessRunnerError>, Never>?
        var hasExited = false
    }

    private let state: OSAllocatedUnfairLock<State>

    init(continuation: CheckedContinuation<Result<ProcessOutput, ProcessRunnerError>, Never>) {
        state = OSAllocatedUnfairLock(initialState: State(continuation: continuation))
    }

    /// Whether the process has not been reaped yet. Signals are sent only while this is true,
    /// so a reused PID is never killed.
    var isRunning: Bool {
        state.withLock { !$0.hasExited }
    }

    func markExited() {
        state.withLock { $0.hasExited = true }
    }

    /// Resumes the caller if nobody did yet.
    func finish(_ result: Result<ProcessOutput, ProcessRunnerError>) {
        let continuation = state.withLock { current in
            let pending = current.continuation
            current.continuation = nil
            return pending
        }
        continuation?.resume(returning: result)
    }

    /// Called at the deadline. Returns `true` when the process was still running, after
    /// resuming the caller with `.timedOut`.
    func expire() -> Bool {
        let continuation = state.withLock {
            current -> CheckedContinuation<Result<ProcessOutput, ProcessRunnerError>, Never>? in
            guard !current.hasExited else {
                return nil
            }
            let pending = current.continuation
            current.continuation = nil
            return pending
        }
        guard let continuation else {
            return false
        }
        continuation.resume(returning: .failure(.timedOut))
        return true
    }
}
