import Foundation

/// Bundled entries take precedence. Persist additions before exposing their IDs to the queue.
struct FeedSync {
    static let remoteURL = URL(string: "https://raw.githubusercontent.com/drjonah/sublex/main/data/words.json")!
    static let minInterval: TimeInterval = 6 * 3600
    private static let lastSyncKey = "feedSync.lastSync"
    private static let retryKey = "feedSync.retry"

    var defaults: UserDefaults = .standard
    var session: URLSession = .shared
    var cacheURL = URL.applicationSupportDirectory.appendingPathComponent("feed.json")

    func shouldSync(now: Date = Date()) -> Bool {
        let last = defaults.object(forKey: Self.lastSyncKey) as? Date ?? .distantPast
        let retry = defaults.object(forKey: Self.retryKey) as? Date ?? .distantPast
        return now >= retry && now.timeIntervalSince(last) >= Self.minInterval
    }

    func cached() -> [Word] {
        guard let data = try? Data(contentsOf: cacheURL) else { return [] }
        return (try? WordFeed.decode(data)) ?? []
    }

    func fetch(now: Date = Date()) async -> [Word] {
        guard shouldSync(now: now) else { return [] }
        defaults.set(now.addingTimeInterval(300), forKey: Self.retryKey)
        do {
            let (data, response) = try await session.data(from: Self.remoteURL)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return [] }
            let downloaded = try WordFeed.decode(data)
            guard !downloaded.isEmpty else { return [] }
            let previous = cached()
            let merged = WordFeed.merging(previous, with: downloaded)
            if merged != previous {
                try JSONEncoder().encode(merged).write(to: cacheURL, options: .atomic)
            }
            defaults.set(now, forKey: Self.lastSyncKey)
            defaults.removeObject(forKey: Self.retryKey)
            return merged
        } catch {
            return []
        }
    }
}
