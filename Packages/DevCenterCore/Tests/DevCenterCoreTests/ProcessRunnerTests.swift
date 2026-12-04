import Foundation
import Testing

@testable import DevCenterCore

struct ProcessRunnerTests {
    private let shell = URL(fileURLWithPath: "/bin/sh")

    @Test func returnsOutputAndExitCode() async throws {
        let output = try await ProcessRunner().run(
            shell, arguments: ["-c", "echo hello; exit 3"], timeout: .seconds(5))
        #expect(output.exitCode == 3)
        #expect(String(decoding: output.standardOutput, as: UTF8.self) == "hello\n")
    }

    @Test func timeoutReturnsEvenWhenAGrandchildHoldsThePipe() async {
        // The background sleep inherits stdout, so reading to end of file would block for 5 s.
        let clock = ContinuousClock()
        let start = clock.now
        await #expect(throws: ProcessRunnerError.timedOut) {
            try await ProcessRunner().run(self.shell, arguments: ["-c", "sleep 5 & wait"], timeout: .milliseconds(300))
        }
        #expect(clock.now - start < .seconds(2))
    }

    @Test func missingExecutableFailsToLaunch() async {
        await #expect(throws: ProcessRunnerError.launchFailed) {
            try await ProcessRunner().run(
                URL(fileURLWithPath: "/nonexistent/tool"), arguments: [], timeout: .seconds(1))
        }
    }

    @Test func discardedOutputDoesNotWaitForBackgroundChildren() async throws {
        // Like `colima start`: the tool exits but leaves a child holding stdout.
        let clock = ContinuousClock()
        let start = clock.now
        let output = try await ProcessRunner().run(
            shell, arguments: ["-c", "sleep 5 & exit 0"], timeout: .seconds(4), capturesOutput: false)
        #expect(output.exitCode == 0)
        #expect(clock.now - start < .seconds(2))
    }
}
