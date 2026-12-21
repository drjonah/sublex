import Foundation

/// Shared App Group for the widget snapshot. Unsigned Simulator builds often lack
/// provisioning, so callers fall back to `UserDefaults.standard`.
enum AppGroup {
    static let identifier = "group.com.drjonah.sublex"

    static var isAvailable: Bool {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier) != nil
    }

    static var defaults: UserDefaults {
        if isAvailable, let suite = UserDefaults(suiteName: identifier) {
            return suite
        }
        return .standard
    }
}
