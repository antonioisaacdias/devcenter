import Foundation

public enum DiskCleanupItem: String, CaseIterable, Sendable {
    case projectBuildCaches
    case nodeModules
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
    case uv
    case otherCaches
    case logs
    case trash
    case downloads

    private static let deviceSupportPlatforms = ["iOS", "watchOS", "tvOS", "visionOS"]
    private static let buildCacheNames: Set<String> = [".angular", ".next"]
    private static let mavenOutputName = "target"
    private static let mavenProjectFile = "pom.xml"
    private static let nodeModulesName = "node_modules"

    public var isCleanable: Bool {
        self != .downloads
    }

    public var isPerProject: Bool {
        self == .projectBuildCaches || self == .nodeModules
    }

    static func projectItem(forDirectory url: URL, fileExists: (URL) -> Bool) -> DiskCleanupItem? {
        let name = url.lastPathComponent
        if buildCacheNames.contains(name) {
            return .projectBuildCaches
        }
        if name == mavenOutputName, fileExists(url.deletingLastPathComponent().appending(path: mavenProjectFile)) {
            return .projectBuildCaches
        }
        if name == nodeModulesName {
            return .nodeModules
        }
        return nil
    }

    public var relativeRoots: [String] {
        switch self {
        case .xcodeDerivedData:
            return ["Library/Developer/Xcode/DerivedData"]
        case .xcodeDeviceSupport:
            return Self.deviceSupportPlatforms.map { "Library/Developer/Xcode/\($0) DeviceSupport" }
        case .projectBuildCaches, .nodeModules, .docker:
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
        case .uv:
            return [".cache/uv"]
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
