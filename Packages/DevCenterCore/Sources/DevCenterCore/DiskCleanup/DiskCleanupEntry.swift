import Foundation

public struct DiskCleanupEntry: Sendable, Equatable, Identifiable {
    public let url: URL
    public let bytes: UInt64

    public var id: URL {
        url
    }
}
