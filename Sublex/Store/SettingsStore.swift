import Foundation

/// Settings persistence via UserDefaults. The widget reads `WidgetSnapshot`, not this store.
struct SettingsStore {
    static let storageKey = "appSettings"
    var defaults: UserDefaults = .standard

    static var `default`: SettingsStore { SettingsStore() }

    func load() -> AppSettings {
        var settings = AppSettings.default
        if let data = defaults.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            settings = decoded
        }
        if let raw = defaults.string(forKey: AppearanceMode.storageKey),
           let mode = AppearanceMode(rawValue: raw) {
            settings.appearance = mode
        }
        return settings
    }

    func save(_ settings: AppSettings) {
        if let data = try? JSONEncoder().encode(settings) {
            defaults.set(data, forKey: Self.storageKey)
        }
        defaults.set(settings.appearance.rawValue, forKey: AppearanceMode.storageKey)
    }
}
