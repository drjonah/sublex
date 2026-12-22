import Foundation

/// Persists per-word review timestamps and miss counts.
struct ReviewStore {
    var fileURL: URL

    static var `default`: ReviewStore {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return ReviewStore(fileURL: dir.appendingPathComponent("review.json"))
    }

    func load() -> ReviewState {
        guard let data = try? Data(contentsOf: fileURL),
              let state = try? JSONDecoder().decode(ReviewState.self, from: data) else {
            return ReviewState()
        }
        return state
    }

    func save(_ state: ReviewState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    func delete() {
        try? FileManager.default.removeItem(at: fileURL)
    }
}
