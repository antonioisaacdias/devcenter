import Foundation
import Observation

@Observable
@MainActor
public final class DiskCleanupMonitor {
    static let staleDownloadAge: Duration = .seconds(30 * 24 * 60 * 60)
    nonisolated private static let skippedDirectoryNames: Set<String> = ["node_modules", ".git"]

    public private(set) var states: [DiskCleanupItem: DiskCleanupState] = [:]
    public private(set) var projectEntries: [DiskCleanupItem: [DiskCleanupEntry]] = [:]
    public private(set) var cleaningEntryIDs: Set<DiskCleanupEntry.ID> = []
    public private(set) var incompleteItems: Set<DiskCleanupItem> = []
    public private(set) var staleDownloadsBytes: UInt64?

    private let home: URL
    private let runtime: any ContainerRuntime
    @ObservationIgnored private var projectFolders: [URL]
    @ObservationIgnored private var includesNodeModules: Bool

    public init(
        runtime: any ContainerRuntime,
        projectFolders: [URL],
        includesNodeModules: Bool,
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) {
        self.runtime = runtime
        self.projectFolders = projectFolders
        self.includesNodeModules = includesNodeModules
        self.home = home
    }

    public var hasAnalyzed: Bool {
        !states.isEmpty
    }

    public var isBusy: Bool {
        let hasBusyItem = states.values.contains { state in
            switch state {
            case .measuring, .cleaning:
                return true
            case .measured, .noAccess:
                return false
            }
        }
        return hasBusyItem || !cleaningEntryIDs.isEmpty
    }

    public var reclaimableBytes: UInt64 {
        states.reduce(0) { total, entry in
            guard entry.key.isCleanable, case .measured(let bytes) = entry.value else {
                return total
            }
            return total + bytes
        }
    }

    public func url(of item: DiskCleanupItem) -> URL? {
        item.roots(home: home).first
    }

    public func setProjectSearch(folders: [URL], includesNodeModules: Bool) {
        projectFolders = folders
        self.includesNodeModules = includesNodeModules
    }

    public func analyze() {
        Task {
            await analyzeAll()
        }
    }

    public func clean(_ item: DiskCleanupItem) {
        Task {
            await performClean(item)
        }
    }

    public func clean(_ entry: DiskCleanupEntry, of item: DiskCleanupItem) {
        Task {
            await performClean(entry, of: item)
        }
    }

    public func bytes(of selection: DiskCleanupSelection) -> UInt64 {
        selection.bytes(states: states, projectEntries: projectEntries)
    }

    public func clean(_ selection: DiskCleanupSelection) {
        let plan = selection.cleanupPlan(projectEntries: projectEntries)
        Task {
            await performClean(items: plan.items, entries: plan.entries)
        }
    }

    func performClean(items: [DiskCleanupItem], entries: [DiskCleanupItem: [DiskCleanupEntry]]) async {
        for item in items {
            await performClean(item)
        }
        for (item, itemEntries) in entries where !items.contains(item) {
            for entry in itemEntries {
                await performClean(entry, of: item)
            }
        }
    }

    func analyzeAll() async {
        guard !isBusy else {
            return
        }
        states = [:]
        projectEntries = [:]
        incompleteItems = []
        staleDownloadsBytes = nil
        let projectItems = searchedProjectItems()
        let fixedItems = DiskCleanupItem.allCases.filter { !$0.isPerProject }
        for item in fixedItems + projectItems {
            states[item] = .measuring
        }
        await withTaskGroup(of: Void.self) { group in
            for item in fixedItems {
                group.addTask {
                    await self.measure(item)
                }
            }
            group.addTask {
                await self.measureProjects(projectItems)
            }
        }
    }

    func performClean(_ item: DiskCleanupItem) async {
        guard item.isCleanable, case .measured(let bytes) = states[item] else {
            return
        }
        let itemEntryIDs = (projectEntries[item] ?? []).map(\.id)
        guard !itemEntryIDs.contains(where: cleaningEntryIDs.contains) else {
            return
        }
        states[item] = .cleaning(bytes: bytes)
        incompleteItems.remove(item)
        if item.isPerProject {
            await removeProjectEntries(projectEntries[item] ?? [], of: item)
            return
        }
        let isComplete = await removeContents(of: item)
        if !isComplete {
            Log.diskCleanup.error("Cleaning \(item.rawValue, privacy: .public) left files behind")
            incompleteItems.insert(item)
        }
        await measure(item)
    }

    func performClean(_ entry: DiskCleanupEntry, of item: DiskCleanupItem) async {
        guard item.isPerProject, case .measured = states[item], !cleaningEntryIDs.contains(entry.id) else {
            return
        }
        cleaningEntryIDs.insert(entry.id)
        incompleteItems.remove(item)
        await removeProjectEntries([entry], of: item)
        cleaningEntryIDs.remove(entry.id)
    }

    private func searchedProjectItems() -> [DiskCleanupItem] {
        guard !projectFolders.isEmpty else {
            return []
        }
        if includesNodeModules {
            return [.projectBuildCaches, .nodeModules]
        }
        return [.projectBuildCaches]
    }

    private func measure(_ item: DiskCleanupItem) async {
        if item == .docker {
            await measureDocker()
            return
        }
        let home = self.home
        let result = await FileTree.offMain { () -> Result<[URL], FileTreeError> in
            Result { () throws(FileTreeError) in try item.entries(home: home) }
        }
        guard case .success(let entries) = result else {
            states[item] = .noAccess
            return
        }
        if item == .downloads {
            let cutoff = Date().addingTimeInterval(-Self.staleDownloadAge.inSeconds)
            staleDownloadsBytes = await FileTree.offMain {
                FileTree.allocatedBytes(of: entries, accessedBefore: cutoff)
            }
        }
        let bytes = await FileTree.offMain { FileTree.allocatedBytes(of: entries) }
        states[item] = .measured(bytes: bytes)
    }

    private func measureDocker() async {
        if let bytes = await dockerReclaimableBytes() {
            states[.docker] = .measured(bytes: bytes)
            return
        }
        if case .cleaning(let bytes) = states[.docker] {
            states[.docker] = .measured(bytes: bytes)
            return
        }
        states[.docker] = nil
    }

    private func measureProjects(_ items: [DiskCleanupItem]) async {
        guard !items.isEmpty else {
            return
        }
        let folders = FileTree.outermostRoots(projectFolders)
        let wanted = Set(items)
        let found = await FileTree.offMain {
            FileTree.findDirectories(in: folders, skippingNames: Self.skippedDirectoryNames) { url in
                let item = DiskCleanupItem.projectItem(forDirectory: url) { fileURL in
                    FileManager.default.fileExists(atPath: fileURL.path)
                }
                return item.flatMap { wanted.contains($0) ? $0 : nil }
            }
        }
        for item in items {
            let urls = found.filter { $0.match == item }.map(\.url)
            let entries = await FileTree.offMain {
                urls.map { DiskCleanupEntry(url: $0, bytes: FileTree.allocatedBytes(of: $0)) }
            }
            setProjectEntries(entries, of: item)
        }
    }

    private func removeProjectEntries(_ entries: [DiskCleanupEntry], of item: DiskCleanupItem) async {
        let urls = entries.map(\.url)
        let isComplete = await FileTree.offMain { FileTree.removeAll(urls) }
        if !isComplete {
            Log.diskCleanup.error("Cleaning \(item.rawValue, privacy: .public) left files behind")
            incompleteItems.insert(item)
        }
        let removedIDs = await FileTree.offMain {
            Set(urls.filter { !FileManager.default.fileExists(atPath: $0.path) })
        }
        let remaining = (projectEntries[item] ?? []).filter { !removedIDs.contains($0.id) }
        setProjectEntries(remaining, of: item)
    }

    private func setProjectEntries(_ entries: [DiskCleanupEntry], of item: DiskCleanupItem) {
        projectEntries[item] = entries.sorted { $0.bytes > $1.bytes }
        states[item] = .measured(bytes: entries.reduce(0) { $0 + $1.bytes })
    }

    private func removeContents(of item: DiskCleanupItem) async -> Bool {
        if item == .docker {
            return await pruneDocker()
        }
        let home = self.home
        return await FileTree.offMain {
            guard let entries = try? item.entries(home: home) else {
                return false
            }
            return FileTree.removeAll(entries)
        }
    }

    private func dockerProfiles() async -> [ColimaProfile] {
        do {
            return try await runtime.listProfiles().filter { $0.isRunning && $0.usesDocker }
        } catch {
            Log.diskCleanup.debug("Listing Colima profiles failed: \(String(describing: error), privacy: .public)")
            return []
        }
    }

    private func dockerReclaimableBytes() async -> UInt64? {
        var total: UInt64?
        for profile in await dockerProfiles() {
            do {
                let bytes = try await runtime.reclaimableBytes(in: profile)
                total = (total ?? 0) + bytes
            } catch {
                Log.diskCleanup.debug(
                    "Docker usage of \(profile.name, privacy: .public) failed: \(String(describing: error), privacy: .public)"
                )
            }
        }
        return total
    }

    private func pruneDocker() async -> Bool {
        var isComplete = true
        for profile in await dockerProfiles() {
            do {
                try await runtime.prune(in: profile)
            } catch {
                Log.diskCleanup.error(
                    "Docker prune of \(profile.name, privacy: .public) failed: \(String(describing: error), privacy: .public)"
                )
                isComplete = false
            }
        }
        return isComplete
    }
}
