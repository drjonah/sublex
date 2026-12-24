import Foundation

/// Remote catalog sync. GitHub Pages is preferred; the raw GitHub feed and the
/// on-disk cache remain available when Pages is unpublished or the device is offline.
struct FeedSync {
    static let pagesURL = URL(string: "https://drjonah.github.io/sublex/words.json")!
    static let fallbackURL = URL(string: "https://raw.githubusercontent.com/drjonah/sublex/main/data/words.json")!
    /// Primary remote. Kept as `remoteURL` for existing call sites.
    static let remoteURL = pagesURL
    static let minInterval: TimeInterval = 6 * 3600
    private static let lastSyncKey = "feedSync.lastSync"
    private static let retryKey = "feedSync.retry"

    var defaults: UserDefaults = .standard
    var session: URLSession = .shared
    var cacheURL = URL.applicationSupportDirectory.appendingPathComponent("feed.json")
    var pagesURL: URL = FeedSync.pagesURL
    var fallbackURL: URL = FeedSync.fallbackURL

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
        let previous = cached()
        for url in [pagesURL, fallbackURL] {
            guard !Task.isCancelled else { break }
            if let words = await load(from: url, previous: previous) {
                defaults.set(now, forKey: Self.lastSyncKey)
                defaults.removeObject(forKey: Self.retryKey)
                return words
            }
        }
        return []
    }

    private func load(from url: URL, previous: [Word]) async -> [Word]? {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        if !previous.isEmpty {
            request.setValue(defaults.string(forKey: etagKey(url)), forHTTPHeaderField: "If-None-Match")
            request.setValue(defaults.string(forKey: modifiedKey(url)), forHTTPHeaderField: "If-Modified-Since")
        }
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { return nil }
            if http.statusCode == 304 { return previous.isEmpty ? nil : previous }
            guard http.statusCode == 200 else { return nil }
            let words = try WordFeed.decode(data)
            // The feed is append-only. A partial response must never erase a saved ID.
            let ids = Set(words.map(\.id))
            guard !words.isEmpty, previous.allSatisfy({ ids.contains($0.id) }) else { return nil }
            if words != previous {
                try FileManager.default.createDirectory(at: cacheURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                try data.write(to: cacheURL, options: .atomic)
            }
            // Both URLs share one file. Only the source of that file has valid validators.
            let other = url == pagesURL ? fallbackURL : pagesURL
            defaults.removeObject(forKey: etagKey(other))
            defaults.removeObject(forKey: modifiedKey(other))
            defaults.set(http.value(forHTTPHeaderField: "ETag"), forKey: etagKey(url))
            defaults.set(http.value(forHTTPHeaderField: "Last-Modified"), forKey: modifiedKey(url))
            return words
        } catch {
            return nil
        }
    }

    private func etagKey(_ url: URL) -> String { "feedSync.etag.\(url.absoluteString)" }
    private func modifiedKey(_ url: URL) -> String { "feedSync.modified.\(url.absoluteString)" }
}
