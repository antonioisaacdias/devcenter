struct DockerDiskUsagePayload: Decodable {
    static let anonymousVolumeLabel = "com.docker.volume.anonymous"

    struct ImagePayload: Decodable {
        let containers: Int
        let size: Int64
        let sharedSize: Int64

        enum CodingKeys: String, CodingKey {
            case containers = "Containers"
            case size = "Size"
            case sharedSize = "SharedSize"
        }
    }

    struct VolumePayload: Decodable {
        struct UsagePayload: Decodable {
            let refCount: Int
            let size: Int64

            enum CodingKeys: String, CodingKey {
                case refCount = "RefCount"
                case size = "Size"
            }
        }

        let labels: [String: String]?
        let usageData: UsagePayload?

        enum CodingKeys: String, CodingKey {
            case labels = "Labels"
            case usageData = "UsageData"
        }
    }

    struct BuildCachePayload: Decodable {
        let inUse: Bool
        let shared: Bool
        let size: Int64

        enum CodingKeys: String, CodingKey {
            case inUse = "InUse"
            case shared = "Shared"
            case size = "Size"
        }
    }

    let images: [ImagePayload]?
    let volumes: [VolumePayload]?
    let buildCache: [BuildCachePayload]?

    enum CodingKeys: String, CodingKey {
        case images = "Images"
        case volumes = "Volumes"
        case buildCache = "BuildCache"
    }

    var reclaimableBytes: UInt64 {
        let unusedImages = (images ?? [])
            .filter { $0.containers == 0 }
            .map { $0.size - max($0.sharedSize, 0) }
        let anonymousVolumes = (volumes ?? [])
            .filter { $0.labels?[Self.anonymousVolumeLabel] != nil && $0.usageData?.refCount == 0 }
            .map { $0.usageData?.size ?? 0 }
        let idleBuildCache = (buildCache ?? [])
            .filter { !$0.inUse && !$0.shared }
            .map(\.size)
        let sizes = unusedImages + anonymousVolumes + idleBuildCache
        return sizes.reduce(0) { $0 + UInt64(max($1, 0)) }
    }
}
