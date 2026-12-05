import DevCenterCore
import Foundation

extension DiskCleanupItem {
    var title: String {
        switch self {
        case .projectBuildCaches:
            return String(localized: "Project build caches")
        case .nodeModules:
            return String(localized: "node_modules")
        case .xcodeDerivedData:
            return String(localized: "Xcode DerivedData")
        case .xcodeDeviceSupport:
            return String(localized: "Xcode device support")
        case .docker:
            return String(localized: "Docker")
        case .homebrew:
            return String(localized: "Homebrew cache")
        case .npm:
            return String(localized: "npm cache")
        case .pnpm:
            return String(localized: "pnpm store")
        case .yarn:
            return String(localized: "Yarn cache")
        case .gradle:
            return String(localized: "Gradle cache")
        case .maven:
            return String(localized: "Maven repository")
        case .pip:
            return String(localized: "pip cache")
        case .swiftPM:
            return String(localized: "SwiftPM cache")
        case .uv:
            return String(localized: "uv cache")
        case .otherCaches:
            return String(localized: "Other app caches")
        case .logs:
            return String(localized: "Logs")
        case .trash:
            return String(localized: "Trash")
        case .downloads:
            return String(localized: "Downloads")
        }
    }

    var hint: String {
        switch self {
        case .projectBuildCaches:
            return String(localized: ".angular, .next and Maven target folders in your project folders")
        case .nodeModules:
            return String(localized: "node_modules folders in your project folders. Run npm install to restore them.")
        case .docker:
            return String(localized: "Unused images, build cache and anonymous volumes")
        case .otherCaches:
            return String(localized: "~/Library/Caches, except the caches listed above")
        default:
            return relativeRoots.map { "~/\($0)" }.joined(separator: "\n")
        }
    }
}
