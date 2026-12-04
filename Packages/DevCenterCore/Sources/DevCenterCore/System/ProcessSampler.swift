import Foundation

/// One row of the process list.
public struct ProcessUsage: Sendable, Equatable, Identifiable {
    public let id: Int32
    public let name: String
    /// `ps` CPU usage, 0–100 per core (a multi-threaded process can exceed 100).
    public let cpuPercent: Double
    public let residentBytes: UInt64

    init(id: Int32, name: String, cpuPercent: Double, residentBytes: UInt64) {
        self.id = id
        self.name = name
        self.cpuPercent = cpuPercent
        self.residentBytes = residentBytes
    }
}

/// The heaviest processes by CPU and by memory.
public struct TopProcesses: Sendable, Equatable {
    public let byCPU: [ProcessUsage]
    public let byMemory: [ProcessUsage]

    init(byCPU: [ProcessUsage], byMemory: [ProcessUsage]) {
        self.byCPU = byCPU
        self.byMemory = byMemory
    }

    private static let bytesPerKibibyte: UInt64 = 1024

    static func top(from processes: [ProcessUsage], limit: Int) -> TopProcesses {
        TopProcesses(
            byCPU: Array(processes.sorted { $0.cpuPercent > $1.cpuPercent }.prefix(limit)),
            byMemory: Array(processes.sorted { $0.residentBytes > $1.residentBytes }.prefix(limit))
        )
    }

    /// Parses `ps -Axo pid=,pcpu=,rss=,comm=` output (run with `LC_ALL=C`). RSS is in KiB.
    /// Lines that do not parse are skipped.
    static func parse(psOutput: String) -> [ProcessUsage] {
        psOutput.split(separator: "\n").compactMap(parseLine)
    }

    private static func parseLine(_ line: Substring) -> ProcessUsage? {
        let fields = line.split(separator: " ", maxSplits: 3, omittingEmptySubsequences: true)
        guard fields.count == 4 else {
            return nil
        }
        guard let processID = Int32(fields[0]), let cpu = Double(fields[1]), let residentKiB = UInt64(fields[2]) else {
            return nil
        }
        let command = String(fields[3])
        let name = URL(fileURLWithPath: command).lastPathComponent
        return ProcessUsage(id: processID, name: name, cpuPercent: cpu, residentBytes: residentKiB * bytesPerKibibyte)
    }
}

/// Lists every process through `/bin/ps`. `ps` is setuid root, so unlike libproc it also
/// sees root and other users' processes (kernel_task, WindowServer).
struct ProcessSampler: Sendable {
    static let rowLimit = 5
    private static let psURL = URL(fileURLWithPath: "/bin/ps")
    private static let timeout: Duration = .seconds(2)

    private let runner = ProcessRunner()

    func sample() async -> TopProcesses? {
        let arguments = ["-Axo", "pid=,pcpu=,rss=,comm="]
        guard let output = try? await runner.run(Self.psURL, arguments: arguments, timeout: Self.timeout) else {
            return nil
        }
        guard output.exitCode == 0 else {
            return nil
        }
        let text = String(decoding: output.standardOutput, as: UTF8.self)
        return TopProcesses.top(from: TopProcesses.parse(psOutput: text), limit: Self.rowLimit)
    }
}
