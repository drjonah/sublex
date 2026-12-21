import Foundation

/// Persists `WidgetSnapshot` in the App Group suite, or `UserDefaults.standard` when
/// the group container is unavailable (unsigned Simulator).
struct WidgetSnapshotStore {
    static let storageKey = "widgetSnapshot"
    var defaults: UserDefaults

    static var shared: WidgetSnapshotStore { WidgetSnapshotStore(defaults: AppGroup.defaults) }

    init(defaults: UserDefaults = AppGroup.defaults) {
        self.defaults = defaults
    }

    func load() -> WidgetSnapshot? {
        guard let data = defaults.data(forKey: Self.storageKey) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    func save(_ snapshot: WidgetSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }
}
