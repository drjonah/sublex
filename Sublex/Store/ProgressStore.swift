import Foundation

/// Local persistence for queue progress. The widget reads `WidgetSnapshot` from the App Group.
struct ProgressStore {
    var fileURL: URL

    static var `default`: ProgressStore {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return ProgressStore(fileURL: dir.appendingPathComponent("progress.json"))
    }

    func load() -> QueueState? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(QueueState.self, from: data)
    }

    func save(_ state: QueueState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    func delete() {
        try? FileManager.default.removeItem(at: fileURL)
    }
}
