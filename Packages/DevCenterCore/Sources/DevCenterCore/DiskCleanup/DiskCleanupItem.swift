import Foundation

public enum DiskCleanupItem: String, CaseIterable, Sendable {
    case xcodeDerivedData
    case xcodeDeviceSupport
    case docker
    case homebrew
    case npm
    case pnpm
    case yarn
    case gradle
    case maven
    case pip
    case swiftPM
    case otherCaches
    case logs
    case trash
    case downloads

    private static let deviceSupportPlatforms = ["iOS", "watchOS", "tvOS", "visionOS"]

    public var isCleanable: Bool {
        self != .downloads
    }

    public var relativeRoots: [String] {
        switch self {
        case .xcodeDerivedData:
            return ["Library/Developer/Xcode/DerivedData"]
        case .xcodeDeviceSupport:
            return Self.deviceSupportPlatforms.map { "Library/Developer/Xcode/\($0) DeviceSupport" }
        case .docker:
            return []
        case .homebrew:
            return ["Library/Caches/Homebrew"]
        case .npm:
            return [".npm/_cacache"]
        case .pnpm:
            return ["Library/Caches/pnpm", "Library/pnpm/store"]
        case .yarn:
            return ["Library/Caches/Yarn", ".yarn/berry/cache"]
        case .gradle:
            return [".gradle/caches"]
        case .maven:
            return [".m2/repository"]
        case .pip:
            return ["Library/Caches/pip"]
        case .swiftPM:
            return ["Library/Caches/org.swift.swiftpm"]
        case .otherCaches:
            return ["Library/Caches"]
        case .logs:
            return ["Library/Logs"]
        case .trash:
            return [".Trash"]
        case .downloads:
            return ["Downloads"]
        }
    }

    func roots(home: URL) -> [URL] {
        relativeRoots.map { home.appending(path: $0, directoryHint: .isDirectory) }
    }

    func entries(home: URL) throws(FileTreeError) -> [URL] {
        let otherRoots = Self.allCases.filter { $0 != self }.flatMap { $0.roots(home: home) }
        return try FileTree.entries(in: roots(home: home), excluding: otherRoots)
    }
}
