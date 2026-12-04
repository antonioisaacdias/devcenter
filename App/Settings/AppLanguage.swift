import AppKit
import Foundation

/// Per-app language override, the same mechanism as System Settings › Language & Region › Apps.
/// Takes effect after a relaunch.
enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case english = "en"
    case portugueseBrazil = "pt-BR"

    private static let languagesKey = "AppleLanguages"

    var id: String { rawValue }

    /// Reads the app's own domain only; `UserDefaults.standard` would also return the global list.
    static var current: AppLanguage {
        guard let bundleID = Bundle.main.bundleIdentifier,
              let languages = UserDefaults.standard.persistentDomain(forName: bundleID)?[languagesKey] as? [String],
              let first = languages.first
        else {
            return .system
        }
        return AppLanguage(rawValue: first) ?? .system
    }

    func apply() {
        switch self {
        case .system:
            UserDefaults.standard.removeObject(forKey: Self.languagesKey)
        case .english, .portugueseBrazil:
            UserDefaults.standard.set([rawValue], forKey: Self.languagesKey)
        }
    }

    static func relaunch() {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, _ in
            Task { @MainActor in
                NSApp.terminate(nil)
            }
        }
    }
}
