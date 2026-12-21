import Foundation

/// Silent, throttled sync of the static words.json hosted in the repo.
/// Only returns words; merging into the queue never touches user progress.
struct FeedSync {
    static let remoteURL = URL(string: "https://raw.githubusercontent.com/drjonah/sublex/main/data/words.json")!
    static let minInterval: TimeInterval = 6 * 3600
    private static let lastSyncKey = "feedSync.lastSync"

    var defaults: UserDefaults = .standard
    var session: URLSession = .shared

    func shouldSync(now: Date = Date()) -> Bool {
        guard let last = defaults.object(forKey: Self.lastSyncKey) as? Date else { return true }
        return now.timeIntervalSince(last) >= Self.minInterval
    }

    func fetch(now: Date = Date()) async -> [Word] {
        guard shouldSync(now: now) else { return [] }
        defaults.set(now, forKey: Self.lastSyncKey)
        guard let (data, response) = try? await session.data(from: Self.remoteURL),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let words = try? WordFeed.decode(data) else { return [] }
        return words
    }
}
