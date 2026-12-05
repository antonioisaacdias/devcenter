import Foundation
import Testing

@testable import DevCenterCore

@MainActor
struct DiskCleanupMonitorTests {
    private static let fileBytes = 10_000
    private let profile = ColimaProfile(
        name: "default", isRunning: true, cpuCount: 4, memoryBytes: 0, runtime: "docker")

    private func bytes(_ state: DiskCleanupState?) -> UInt64? {
        guard case .measured(let bytes) = state else {
            return nil
        }
        return bytes
    }

    @Test func otherCachesExcludeCachesOwnedByOtherItems() throws {
        let home = try TemporaryHome()
        defer { home.remove() }
        try home.file("Library/Caches/Homebrew/a.bin", bytes: 1)
        try home.file("Library/Caches/pip/b.bin", bytes: 1)
        try home.file("Library/Caches/com.example/c.bin", bytes: 1)

        let entries = try DiskCleanupItem.otherCaches.entries(home: home.url)

        #expect(entries.map(\.lastPathComponent) == ["com.example"])
    }

    @Test func analyzeMeasuresEachItemAndMissingFoldersAreEmpty() async throws {
        let home = try TemporaryHome()
        defer { home.remove() }
        try home.file("Library/Developer/Xcode/DerivedData/App-abc/build.o", bytes: Self.fileBytes)
        let monitor = DiskCleanupMonitor(runtime: FakeContainerRuntime(), home: home.url)

        await monitor.analyzeAll()

        #expect(try #require(bytes(monitor.states[.xcodeDerivedData])) >= UInt64(Self.fileBytes))
        #expect(bytes(monitor.states[.maven]) == 0)
        #expect(monitor.states[.docker] == nil)
        #expect(!monitor.isBusy)
    }

    @Test func cleanEmptiesTheFolderButKeepsIt() async throws {
        let home = try TemporaryHome()
        defer { home.remove() }
        try home.file("Library/Developer/Xcode/DerivedData/App-abc/build.o", bytes: Self.fileBytes)
        let monitor = DiskCleanupMonitor(runtime: FakeContainerRuntime(), home: home.url)
        await monitor.analyzeAll()

        await monitor.performClean(.xcodeDerivedData)

        #expect(bytes(monitor.states[.xcodeDerivedData]) == 0)
        #expect(home.exists("Library/Developer/Xcode/DerivedData"))
        #expect(!home.exists("Library/Developer/Xcode/DerivedData/App-abc"))
        #expect(monitor.incompleteItems.isEmpty)
    }

    @Test func downloadsAreNeverCleaned() async throws {
        let home = try TemporaryHome()
        defer { home.remove() }
        try home.file("Downloads/report.pdf", bytes: Self.fileBytes)
        let monitor = DiskCleanupMonitor(runtime: FakeContainerRuntime(), home: home.url)
        await monitor.analyzeAll()

        await monitor.performClean(.downloads)

        #expect(home.exists("Downloads/report.pdf"))
        #expect(monitor.staleDownloadsBytes == 0)
    }

    @Test func dockerSumsRunningProfilesAndPrunes() async throws {
        let home = try TemporaryHome()
        defer { home.remove() }
        let runtime = FakeContainerRuntime()
        let stopped = ColimaProfile(name: "other", isRunning: false, cpuCount: 2, memoryBytes: 0, runtime: "docker")
        await runtime.setProfiles(.success([profile, stopped]))
        await runtime.setReclaimable(.success(500))
        let monitor = DiskCleanupMonitor(runtime: runtime, home: home.url)
        await monitor.analyzeAll()
        #expect(bytes(monitor.states[.docker]) == 500)

        await monitor.performClean(.docker)

        #expect(await runtime.prunedProfiles == ["default"])
        #expect(bytes(monitor.states[.docker]) == 0)
    }

    @Test func unreachableDockerIsHidden() async throws {
        let home = try TemporaryHome()
        defer { home.remove() }
        let runtime = FakeContainerRuntime()
        await runtime.setProfiles(.success([profile]))
        await runtime.setReclaimable(.failure(.dockerUnreachable))
        let monitor = DiskCleanupMonitor(runtime: runtime, home: home.url)

        await monitor.analyzeAll()

        #expect(monitor.states[.docker] == nil)
    }

    @Test func reclaimableBytesSkipDownloads() async throws {
        let home = try TemporaryHome()
        defer { home.remove() }
        try home.file("Downloads/report.pdf", bytes: Self.fileBytes)
        let monitor = DiskCleanupMonitor(runtime: FakeContainerRuntime(), home: home.url)

        await monitor.analyzeAll()

        #expect(monitor.reclaimableBytes == 0)
    }
}
