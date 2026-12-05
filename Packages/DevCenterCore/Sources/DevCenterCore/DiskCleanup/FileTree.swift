import Foundation

enum FileTreeError: Error, Sendable, Equatable {
    case noAccess
}

enum FileTree {
    static func entries(in roots: [URL], excluding excluded: [URL]) throws(FileTreeError) -> [URL] {
        let excludedPaths = Set(excluded.map(\.standardizedFileURL.path))
        var result: [URL] = []
        for root in roots {
            let children: [URL]
            do {
                children = try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
            } catch CocoaError.fileReadNoSuchFile {
                continue
            } catch CocoaError.fileReadNoPermission {
                throw .noAccess
            } catch {
                Log.diskCleanup.debug(
                    "Listing \(root.path, privacy: .public) failed: \(String(describing: error), privacy: .public)")
                continue
            }
            result += children.filter { !excludedPaths.contains($0.standardizedFileURL.path) }
        }
        return result
    }

    static func findDirectories<Match>(
        in roots: [URL],
        skippingNames skippedNames: Set<String>,
        classify: (URL) -> Match?
    ) -> [(url: URL, match: Match)] {
        let keys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey, .isPackageKey]
        var found: [(url: URL, match: Match)] = []
        for root in roots {
            guard
                let enumerator = FileManager.default.enumerator(
                    at: root, includingPropertiesForKeys: keys, options: [], errorHandler: { _, _ in true })
            else {
                continue
            }
            for case let url as URL in enumerator {
                let values = try? url.resourceValues(forKeys: Set(keys))
                guard values?.isDirectory == true, values?.isSymbolicLink != true else {
                    continue
                }
                if let match = classify(url) {
                    found.append((url, match))
                    enumerator.skipDescendants()
                } else if values?.isPackage == true || skippedNames.contains(url.lastPathComponent) {
                    enumerator.skipDescendants()
                }
            }
        }
        return found
    }

    static func allocatedBytes(of entries: [URL]) -> UInt64 {
        entries.reduce(0) { $0 + allocatedBytes(of: $1) }
    }

    static func allocatedBytes(of url: URL) -> UInt64 {
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isSymbolicLinkKey, .totalFileAllocatedSizeKey]
        guard let values = try? url.resourceValues(forKeys: keys) else {
            return 0
        }
        let ownBytes = UInt64(max(values.totalFileAllocatedSize ?? 0, 0))
        guard values.isDirectory == true, values.isSymbolicLink != true else {
            return ownBytes
        }
        guard
            let enumerator = FileManager.default.enumerator(
                at: url, includingPropertiesForKeys: [.totalFileAllocatedSizeKey], options: [],
                errorHandler: { _, _ in true })
        else {
            return ownBytes
        }
        var total = ownBytes
        for case let child as URL in enumerator {
            let size = (try? child.resourceValues(forKeys: [.totalFileAllocatedSizeKey]))?.totalFileAllocatedSize
            total += UInt64(max(size ?? 0, 0))
        }
        return total
    }

    static func allocatedBytes(of entries: [URL], accessedBefore cutoff: Date) -> UInt64 {
        let stale = entries.filter { entry in
            let values = try? entry.resourceValues(forKeys: [.contentAccessDateKey])
            guard let date = values?.contentAccessDate else {
                return false
            }
            return date < cutoff
        }
        return allocatedBytes(of: stale)
    }

    static func removeAll(_ entries: [URL]) -> Bool {
        var isComplete = true
        for entry in entries {
            do {
                try FileManager.default.removeItem(at: entry)
            } catch {
                Log.diskCleanup.debug(
                    "Removing \(entry.path, privacy: .public) failed: \(String(describing: error), privacy: .public)")
                isComplete = false
            }
        }
        return isComplete
    }

    static func offMain<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                continuation.resume(returning: work())
            }
        }
    }
}
