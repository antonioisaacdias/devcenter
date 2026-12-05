import Foundation
import Observation

public enum DiskCleanupState: Sendable, Equatable {
    case measuring
    case measured(bytes: UInt64)
    case cleaning(bytes: UInt64)
    case noAccess
}

@Observable
@MainActor
public final class DiskCleanupMonitor {
    static let staleDownloadAge: Duration = .seconds(30 * 24 * 60 * 60)

    public private(set) var states: [DiskCleanupItem: DiskCleanupState] = [:]
    public private(set) var incompleteItems: Set<DiskCleanupItem> = []
    public private(set) var staleDownloadsBytes: UInt64?

    private let home: URL
    private let runtime: any ContainerRuntime

    public init(runtime: any ContainerRuntime, home: URL = FileManager.default.homeDirectoryForCurrentUser) {
        self.runtime = runtime
        self.home = home
    }

    public var hasAnalyzed: Bool {
        !states.isEmpty
    }

    public var isBusy: Bool {
        states.values.contains { state in
            switch state {
            case .measuring, .cleaning:
                return true
            case .measured, .noAccess:
                return false
            }
        }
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

    func analyzeAll() async {
        guard !isBusy else {
            return
        }
        incompleteItems = []
        staleDownloadsBytes = nil
        for item in DiskCleanupItem.allCases {
            states[item] = .measuring
        }
        await withTaskGroup(of: Void.self) { group in
            for item in DiskCleanupItem.allCases {
                group.addTask {
                    await self.measure(item)
                }
            }
        }
    }

    func performClean(_ item: DiskCleanupItem) async {
        guard item.isCleanable, case .measured(let bytes) = states[item] else {
            return
        }
        states[item] = .cleaning(bytes: bytes)
        incompleteItems.remove(item)
        let isComplete = await removeContents(of: item)
        if !isComplete {
            Log.diskCleanup.error("Cleaning \(item.rawValue, privacy: .public) left files behind")
            incompleteItems.insert(item)
        }
        await measure(item)
    }

    private func measure(_ item: DiskCleanupItem) async {
        if item == .docker {
            states[item] = await dockerReclaimableBytes().map { .measured(bytes: $0) }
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
        let bytes = await FileTree.offMain { FileTree.allocatedBytes(of: entries) }
        states[item] = .measured(bytes: bytes)
        if item == .downloads {
            let cutoff = Date().addingTimeInterval(-Self.staleDownloadAge.inSeconds)
            staleDownloadsBytes = await FileTree.offMain {
                FileTree.allocatedBytes(of: entries, accessedBefore: cutoff)
            }
        }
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
        let profiles = (try? await runtime.listProfiles()) ?? []
        return profiles.filter { $0.isRunning && $0.usesDocker }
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
