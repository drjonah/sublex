import Foundation

struct WidgetSnapshotStore {
    static let storageKey = "widgetSnapshot"
    var defaults: UserDefaults

    static var shared: WidgetSnapshotStore { WidgetSnapshotStore(defaults: AppGroup.defaults) }

    init(defaults: UserDefaults = AppGroup.defaults) {
        self.defaults = defaults
    }

    func timeline() -> [WidgetSnapshot] {
        guard let data = defaults.data(forKey: Self.storageKey) else { return [] }
        let decoder = JSONDecoder()
        if let snapshots = try? decoder.decode([WidgetSnapshot].self, from: data) { return snapshots }
        if let legacy = try? decoder.decode(WidgetSnapshot.self, from: data) { return [legacy] }
        return []
    }

    func load() -> WidgetSnapshot? { timeline().first }
    func save(_ snapshot: WidgetSnapshot) { save([snapshot]) }

    @discardableResult
    func save(_ snapshots: [WidgetSnapshot]) -> Bool {
        guard let data = try? JSONEncoder().encode(snapshots), timeline() != snapshots else { return false }
        defaults.set(data, forKey: Self.storageKey)
        return true
    }
}
