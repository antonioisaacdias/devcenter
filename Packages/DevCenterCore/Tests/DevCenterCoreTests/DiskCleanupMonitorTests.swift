import Foundation
import Testing

@testable import DevCenterCore

@MainActor
struct DiskCleanupMonitorTests {
    private static let fileBytes = 10_000
    private let profile = ColimaProfile(
        name: "default", isRunning: true, cpuCount: 4, memoryBytes: 0, runtime: "docker")

    private func makeMonitor(
        home: TemporaryHome,
        runtime: FakeContainerRuntime = FakeContainerRuntime(),
        includesNodeModules: Bool = false
    ) -> DiskCleanupMonitor {
        DiskCleanupMonitor(
            runtime: runtime,
            projectFolders: [home.url.appending(path: "Projects")],
            includesNodeModules: includesNodeModules,
            home: home.url)
    }

    private func makeProjects(in home: TemporaryHome) throws {
        try home.file("Projects/web/.angular/cache/a.bin", bytes: Self.fileBytes)
        try home.file("Projects/web/node_modules/lib/.angular/cache/b.bin", bytes: Self.fileBytes)
        try home.file("Projects/site/.next/server/c.bin", bytes: Self.fileBytes)
        try home.file("Projects/api/pom.xml", bytes: 1)
        try home.file("Projects/api/target/classes/d.bin", bytes: Self.fileBytes)
        try home.file("Projects/notes/target/keep.bin", bytes: Self.fileBytes)
    }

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
        let monitor = makeMonitor(home: home)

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
        let monitor = makeMonitor(home: home)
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
        let monitor = makeMonitor(home: home)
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
        let monitor = makeMonitor(home: home, runtime: runtime)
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
        let monitor = makeMonitor(home: home, runtime: runtime)

        await monitor.analyzeAll()

        #expect(monitor.states[.docker] == nil)
    }

    @Test func reclaimableBytesSkipDownloads() async throws {
        let home = try TemporaryHome()
        defer { home.remove() }
        try home.file("Downloads/report.pdf", bytes: Self.fileBytes)
        let monitor = makeMonitor(home: home)

        await monitor.analyzeAll()

        #expect(monitor.reclaimableBytes == 0)
    }

    @Test func projectCachesAreFoundOutsideNodeModulesAndMavenTargetNeedsPom() async throws {
        let home = try TemporaryHome()
        defer { home.remove() }
        try makeProjects(in: home)
        let monitor = makeMonitor(home: home)

        await monitor.analyzeAll()

        let names = (monitor.projectEntries[.projectBuildCaches] ?? []).map {
            $0.url.deletingLastPathComponent().lastPathComponent + "/" + $0.url.lastPathComponent
        }
        #expect(Set(names) == ["web/.angular", "site/.next", "api/target"])
        #expect(monitor.states[.nodeModules] == nil)
    }

    @Test func nodeModulesAreMeasuredOnlyWhenIncluded() async throws {
        let home = try TemporaryHome()
        defer { home.remove() }
        try makeProjects(in: home)
        let monitor = makeMonitor(home: home, includesNodeModules: true)

        await monitor.analyzeAll()

        #expect(monitor.projectEntries[.nodeModules]?.count == 1)
        #expect(try #require(bytes(monitor.states[.nodeModules])) >= UInt64(Self.fileBytes))
    }

    @Test func cleaningOneProjectEntryKeepsTheOthers() async throws {
        let home = try TemporaryHome()
        defer { home.remove() }
        try makeProjects(in: home)
        let monitor = makeMonitor(home: home)
        await monitor.analyzeAll()
        let entries = try #require(monitor.projectEntries[.projectBuildCaches])
        let angular = try #require(entries.first { $0.url.lastPathComponent == ".angular" })
        let totalBefore = try #require(bytes(monitor.states[.projectBuildCaches]))

        await monitor.performClean(angular, of: .projectBuildCaches)

        #expect(!home.exists("Projects/web/.angular"))
        #expect(home.exists("Projects/site/.next"))
        #expect(monitor.projectEntries[.projectBuildCaches]?.count == 2)
        #expect(bytes(monitor.states[.projectBuildCaches]) == totalBefore - angular.bytes)
        #expect(monitor.cleaningEntryIDs.isEmpty)
    }

    @Test func cleaningProjectCachesRemovesEveryEntry() async throws {
        let home = try TemporaryHome()
        defer { home.remove() }
        try makeProjects(in: home)
        let monitor = makeMonitor(home: home)
        await monitor.analyzeAll()

        await monitor.performClean(.projectBuildCaches)

        #expect(bytes(monitor.states[.projectBuildCaches]) == 0)
        #expect(home.exists("Projects/web/node_modules/lib/.angular"))
        #expect(home.exists("Projects/notes/target/keep.bin"))
        #expect(home.exists("Projects/api/pom.xml"))
    }

    @Test func noProjectFoldersHideProjectItems() async throws {
        let home = try TemporaryHome()
        defer { home.remove() }
        let monitor = DiskCleanupMonitor(
            runtime: FakeContainerRuntime(), projectFolders: [], includesNodeModules: true, home: home.url)

        await monitor.analyzeAll()

        #expect(monitor.states[.projectBuildCaches] == nil)
        #expect(monitor.states[.nodeModules] == nil)
    }

    @Test func cleaningASelectionRemovesOnlyTheSelectedItemsAndEntries() async throws {
        let home = try TemporaryHome()
        defer { home.remove() }
        try makeProjects(in: home)
        try home.file("Library/Logs/app.log", bytes: Self.fileBytes)
        try home.file(".m2/repository/lib.jar", bytes: Self.fileBytes)
        let monitor = makeMonitor(home: home)
        await monitor.analyzeAll()
        let entries = try #require(monitor.projectEntries[.projectBuildCaches])
        let next = try #require(entries.first { $0.url.lastPathComponent == ".next" })

        await monitor.performClean(items: [.logs], entries: [.projectBuildCaches: [next]])

        #expect(!home.exists("Library/Logs/app.log"))
        #expect(!home.exists("Projects/site/.next"))
        #expect(home.exists("Projects/web/.angular"))
        #expect(home.exists(".m2/repository/lib.jar"))
        #expect(!monitor.isBusy)
    }
}
