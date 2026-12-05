import DevCenterCore
import Foundation

extension DiskCleanupItem {
    var title: String {
        switch self {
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
        case .docker:
            return String(localized: "Unused images, build cache and anonymous volumes")
        case .otherCaches:
            return String(localized: "~/Library/Caches, except the caches listed above")
        default:
            return relativeRoots.map { "~/\($0)" }.joined(separator: "\n")
        }
    }
}
