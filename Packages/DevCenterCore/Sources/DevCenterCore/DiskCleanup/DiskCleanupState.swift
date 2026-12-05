public enum DiskCleanupState: Sendable, Equatable {
    case measuring
    case measured(bytes: UInt64)
    case cleaning(bytes: UInt64)
    case noAccess
}
