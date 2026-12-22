import Foundation

/// Custom lists persistence.
struct ListsStore {
    var fileURL: URL

    static var `default`: ListsStore {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return ListsStore(fileURL: dir.appendingPathComponent("lists.json"))
    }

    func load() -> ListsState {
        guard let data = try? Data(contentsOf: fileURL),
              let state = try? JSONDecoder().decode(ListsState.self, from: data) else {
            return ListsState()
        }
        return state
    }

    func save(_ state: ListsState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    func delete() {
        try? FileManager.default.removeItem(at: fileURL)
    }
}
