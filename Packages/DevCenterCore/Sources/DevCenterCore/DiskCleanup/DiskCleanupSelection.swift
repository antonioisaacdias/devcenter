public struct DiskCleanupSelection: Sendable, Equatable {
    public enum Mark: Sendable {
        case off
        case partial
        case on
    }

    public private(set) var items: Set<DiskCleanupItem> = []
    public private(set) var entryIDs: Set<DiskCleanupEntry.ID> = []

    public init() {}

    public var count: Int {
        items.count + entryIDs.count
    }

    public func mark(for item: DiskCleanupItem, entries: [DiskCleanupEntry]) -> Mark {
        guard item.isPerProject else {
            return items.contains(item) ? .on : .off
        }
        let selectedCount = entries.filter { entryIDs.contains($0.id) }.count
        if selectedCount == 0 {
            return .off
        }
        if selectedCount == entries.count {
            return .on
        }
        return .partial
    }

    public func mark(for entry: DiskCleanupEntry) -> Mark {
        entryIDs.contains(entry.id) ? .on : .off
    }

    public mutating func toggle(_ item: DiskCleanupItem, entries: [DiskCleanupEntry]) {
        if item.isPerProject {
            toggleAll(entries, isSelected: mark(for: item, entries: entries) == .on)
            return
        }
        if items.contains(item) {
            items.remove(item)
        } else {
            items.insert(item)
        }
    }

    public mutating func toggle(_ entry: DiskCleanupEntry) {
        if entryIDs.contains(entry.id) {
            entryIDs.remove(entry.id)
        } else {
            entryIDs.insert(entry.id)
        }
    }

    func bytes(states: [DiskCleanupItem: DiskCleanupState], projectEntries: [DiskCleanupItem: [DiskCleanupEntry]])
        -> UInt64
    {
        let itemBytes = items.reduce(UInt64(0)) { total, item in
            guard case .measured(let bytes) = states[item] else {
                return total
            }
            return total + bytes
        }
        let entryBytes = projectEntries.values.joined()
            .filter { entryIDs.contains($0.id) }
            .reduce(UInt64(0)) { $0 + $1.bytes }
        return itemBytes + entryBytes
    }

    func cleanupPlan(projectEntries: [DiskCleanupItem: [DiskCleanupEntry]])
        -> (items: [DiskCleanupItem], entries: [DiskCleanupItem: [DiskCleanupEntry]])
    {
        var wholeItems = DiskCleanupItem.allCases.filter { items.contains($0) }
        var partialEntries: [DiskCleanupItem: [DiskCleanupEntry]] = [:]
        for item in DiskCleanupItem.allCases where item.isPerProject {
            let entries = projectEntries[item] ?? []
            switch mark(for: item, entries: entries) {
            case .on:
                wholeItems.append(item)
            case .partial:
                partialEntries[item] = entries.filter { entryIDs.contains($0.id) }
            case .off:
                break
            }
        }
        return (wholeItems, partialEntries)
    }

    private mutating func toggleAll(_ entries: [DiskCleanupEntry], isSelected: Bool) {
        let ids = Set(entries.map(\.id))
        if isSelected {
            entryIDs.subtract(ids)
        } else {
            entryIDs.formUnion(ids)
        }
    }
}
