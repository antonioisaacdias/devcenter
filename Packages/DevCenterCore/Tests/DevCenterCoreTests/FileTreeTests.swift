import Foundation
import Testing

@testable import DevCenterCore

struct FileTreeTests {
    private static let fileBytes = 10_000

    @Test func sizeIncludesNestedFiles() throws {
        let home = try TemporaryHome()
        defer { home.remove() }
        try home.file("root/a/b/one.bin", bytes: Self.fileBytes)
        try home.file("root/two.bin", bytes: Self.fileBytes)

        let bytes = FileTree.allocatedBytes(of: home.url.appending(path: "root"))

        #expect(bytes >= UInt64(2 * Self.fileBytes))
    }

    @Test func sizeDoesNotFollowSymbolicLinks() throws {
        let home = try TemporaryHome()
        defer { home.remove() }
        try home.file("outside/big.bin", bytes: 10 * Self.fileBytes)
        let root = try home.directory("root")
        try FileManager.default.createSymbolicLink(
            at: root.appending(path: "link"), withDestinationURL: home.url.appending(path: "outside"))

        let bytes = FileTree.allocatedBytes(of: root)

        #expect(bytes < UInt64(Self.fileBytes))
    }

    @Test func removingEntriesKeepsSymbolicLinkTargets() throws {
        let home = try TemporaryHome()
        defer { home.remove() }
        try home.file("outside/keep.bin", bytes: Self.fileBytes)
        try home.file("root/drop.bin", bytes: Self.fileBytes)
        let root = home.url.appending(path: "root")
        try FileManager.default.createSymbolicLink(
            at: root.appending(path: "link"), withDestinationURL: home.url.appending(path: "outside"))

        let entries = try FileTree.entries(in: [root], excluding: [])
        let isComplete = FileTree.removeAll(entries)

        #expect(isComplete)
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).isEmpty)
        #expect(home.exists("outside/keep.bin"))
    }

    @Test func entriesSkipMissingRootsAndExcludedPaths() throws {
        let home = try TemporaryHome()
        defer { home.remove() }
        try home.file("caches/Homebrew/x.bin", bytes: 1)
        try home.file("caches/com.example/y.bin", bytes: 1)
        let caches = home.url.appending(path: "caches")

        let entries = try FileTree.entries(
            in: [caches, home.url.appending(path: "missing")],
            excluding: [caches.appending(path: "Homebrew", directoryHint: .isDirectory)])

        #expect(entries.map(\.lastPathComponent) == ["com.example"])
    }

    @Test func staleSizeCountsOnlyEntriesAccessedBeforeCutoff() throws {
        let home = try TemporaryHome()
        defer { home.remove() }
        var old = try home.file("downloads/old.bin", bytes: Self.fileBytes)
        try home.file("downloads/new.bin", bytes: Self.fileBytes)
        var values = URLResourceValues()
        values.contentAccessDate = Date(timeIntervalSinceNow: -60 * 24 * 60 * 60)
        try old.setResourceValues(values)
        let entries = try FileTree.entries(in: [home.url.appending(path: "downloads")], excluding: [])

        let stale = FileTree.allocatedBytes(of: entries, accessedBefore: Date(timeIntervalSinceNow: -24 * 60 * 60))

        #expect(stale == FileTree.allocatedBytes(of: old))
    }

    @Test func staleFoldersUseModificationDateBecauseSizingTouchesAccessDate() throws {
        let home = try TemporaryHome()
        defer { home.remove() }
        try home.file("downloads/old-project/a.bin", bytes: Self.fileBytes)
        var folder = home.url.appending(path: "downloads/old-project")
        var values = URLResourceValues()
        values.contentModificationDate = Date(timeIntervalSinceNow: -60 * 24 * 60 * 60)
        values.contentAccessDate = Date()
        try folder.setResourceValues(values)
        let entries = try FileTree.entries(in: [home.url.appending(path: "downloads")], excluding: [])

        let stale = FileTree.allocatedBytes(of: entries, accessedBefore: Date(timeIntervalSinceNow: -24 * 60 * 60))

        #expect(stale >= UInt64(Self.fileBytes))
    }

    @Test func outermostRootsDropDuplicatesAndNestedFolders() {
        let roots = ["/a/projects", "/a/projects/web", "/a/projects", "/a/projects-old", "/b"].map {
            URL(fileURLWithPath: $0)
        }

        let kept = FileTree.outermostRoots(roots).map(\.path)

        #expect(kept == ["/a/projects", "/a/projects-old", "/b"])
    }
}
