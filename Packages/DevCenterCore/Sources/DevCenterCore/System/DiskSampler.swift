import Foundation

/// Capacity of the startup volume, in bytes.
public struct DiskUsage: Sendable, Equatable {
    public let totalBytes: UInt64
    public let availableBytes: UInt64

    public var usedBytes: UInt64 {
        guard totalBytes > availableBytes else {
            return 0
        }
        return totalBytes - availableBytes
    }

    init(totalBytes: UInt64, availableBytes: UInt64) {
        self.totalBytes = totalBytes
        self.availableBytes = availableBytes
    }
}

struct DiskSampler {
    private static let rootURL = URL(fileURLWithPath: "/")

    func sample() -> DiskUsage? {
        let keys: Set<URLResourceKey> = [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]
        guard let values = try? Self.rootURL.resourceValues(forKeys: keys) else {
            return nil
        }
        guard let total = values.volumeTotalCapacity, let available = values.volumeAvailableCapacityForImportantUsage
        else {
            return nil
        }
        return DiskUsage(totalBytes: UInt64(max(0, total)), availableBytes: UInt64(max(0, available)))
    }
}
