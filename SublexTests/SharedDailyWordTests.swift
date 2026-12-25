import XCTest
@testable import Sublex

final class SharedDailyWordTests: XCTestCase {
    var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    func date(_ day: Int, hour: Int = 9) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    func word(_ id: String, category: WordCategory = .vocab, date: String? = nil) -> Word {
        Word(id: id, word: id, phonetic: "/a/", partOfSpeech: category == .culture ? "CULTURE" : "n.",
             category: category, definition: "d", example: "e",
             links: [WordLink(title: "T", url: URL(string: "https://example.com")!)],
             date: date)
    }

    func catalog() -> [Word] {
        [word("w0"), word("w1"), word("c0", category: .culture), word("w2"), word("c1", category: .culture)]
    }

    func makeEngine() -> QueueEngine {
        var engine = QueueEngine(calendar: calendar, dropTime: 7 * 3600)
        engine.register(catalog())
        return engine
    }

    @MainActor
    func makeModel(store: ProgressStore, now: Date, words: [Word]? = nil, engine: QueueEngine? = nil) -> AppModel {
        AppModel(words: words ?? catalog(), store: store, engine: engine ?? makeEngine(), clock: { now })
    }

    @MainActor
    func testIndependentStoresShareTheSameDailyWord() {
        let now = date(20)
        let storeA = ProgressStore(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let storeB = ProgressStore(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let a = makeModel(store: storeA, now: now)
        let b = makeModel(store: storeB, now: now)
        XCTAssertEqual(a.today?.id, b.today?.id)
        XCTAssertEqual(a.today?.id, makeEngine().sharedWordID(on: date(20, hour: 0)))
        XCTAssertNotNil(a.today)
    }

    func testDatePinnedWordOverridesFallbackIndex() {
        let fallback = makeEngine().sharedWordID(on: date(20, hour: 0))
        let pinnedID = catalog().map(\.id).first { $0 != fallback }!
        let pinned = catalog().map { item -> Word in
            var next = item
            if next.id == pinnedID { next.date = "2026-12-20" }
            return next
        }
        var engine = QueueEngine(calendar: calendar, dropTime: 7 * 3600)
        engine.register(pinned)
        XCTAssertEqual(engine.sharedWordID(on: date(20, hour: 0)), pinnedID)
        XCTAssertNotEqual(fallback, pinnedID)
        var state = engine.seeded(words: pinned, now: date(20))
        XCTAssertEqual(state.currentID, pinnedID)
        engine.rollover(&state, now: date(21))
        XCTAssertEqual(state.currentID, engine.sharedWordID(on: date(21, hour: 0)))
        XCTAssertNil(pinned.first { $0.id == state.currentID }?.date)
    }

    func testSkipUsesDeterministicFallbackThenResumesSharedSchedule() {
        var engine = makeEngine()
        var state = engine.seeded(words: catalog(), now: date(20))
        let shared = state.currentID!
        engine.skip(&state, now: date(20))
        let fallback = state.currentID!
        XCTAssertNotEqual(fallback, shared)
        XCTAssertEqual(fallback, engine.sharedWordID(on: date(20, hour: 0), excluding: [shared]))

        var other = makeEngine()
        var parallel = other.seeded(words: catalog(), now: date(20))
        other.skip(&parallel, now: date(20))
        XCTAssertEqual(parallel.currentID, fallback)

        engine.rollover(&state, now: date(21))
        XCTAssertEqual(state.currentID, engine.sharedWordID(on: date(21, hour: 0)))
        XCTAssertNil(state.skippedToday)
        XCTAssertEqual(state.missed?[fallback], date(20, hour: 7))
    }

    @MainActor
    func testSkipOnAppModelUpdatesTodayAndWidgetThenResumesTomorrow() {
        var now = date(20)
        let suite = "shared.skip.widget.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let widgetStore = WidgetSnapshotStore(defaults: defaults)
        let store = ProgressStore(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let model = AppModel(words: catalog(), store: store, engine: makeEngine(),
                             widgetStore: widgetStore, clock: { now })
        let shared = model.today!.id
        XCTAssertEqual(widgetStore.load()?.word, model.today?.word)
        model.skip()
        XCTAssertNotEqual(model.today?.id, shared)
        XCTAssertEqual(widgetStore.load()?.word, model.today?.word)
        let fallback = model.today!.id
        now = date(21)
        model.refresh()
        XCTAssertEqual(model.today?.id, makeEngine().sharedWordID(on: date(21, hour: 0)))
        XCTAssertEqual(model.history(filter: .missed).map(\.id), [fallback])
        defaults.removePersistentDomain(forName: suite)
    }

    func testMissedDayRolloverUsesTheNewSharedWord() {
        var engine = makeEngine()
        var state = engine.seeded(words: catalog(), now: date(20))
        engine.learn(&state, now: date(20))
        engine.rollover(&state, now: date(21))
        XCTAssertEqual(state.streak, 1)
        let dayTwo = state.currentID!
        XCTAssertEqual(dayTwo, engine.sharedWordID(on: date(21, hour: 0)))
        engine.rollover(&state, now: date(22))
        XCTAssertEqual(state.streak, 0)
        XCTAssertEqual(state.missed?[dayTwo], date(21, hour: 7))
        XCTAssertEqual(state.currentID, engine.sharedWordID(on: date(22, hour: 0)))
        XCTAssertNotEqual(state.currentID, dayTwo)
    }

    func testRolloverAppliesSyncedDaysAndResetsAtGaps() {
        var engine = makeEngine()
        var state = engine.seeded(words: catalog(), now: date(20))
        engine.learn(&state, now: date(20))
        state.learnedDays = ["2026-12-20", "2026-12-21", "2026-12-22", "2026-12-24"]

        engine.rollover(&state, now: date(24))

        XCTAssertTrue(state.isCurrentLearned)
        XCTAssertEqual(state.bestStreak, 3)
        XCTAssertEqual(state.streak, 1)
        let missed = engine.sharedWordID(on: date(23))!
        XCTAssertEqual(state.missed, [missed: date(23, hour: 7)])
        let afterDrop = state
        engine.rollover(&state, now: date(24, hour: 12))
        XCTAssertEqual(state, afterDrop)
    }

    func testRecurringWordNeedsNewDailyCredit() {
        var engine = makeEngine()
        var state = engine.seeded(words: [word("repeat")], now: date(20))
        engine.learn(&state, now: date(20))
        engine.rollover(&state, now: date(21))
        XCTAssertFalse(state.isCurrentLearned)
        engine.learn(&state, now: date(21))
        XCTAssertEqual(state.streak, 2)
        XCTAssertEqual(state.learned["repeat"], date(20))
    }

    func testDifferentCalendarsAndAppendedEntriesKeepSameRotation() {
        var first = makeEngine()
        var other = makeEngine()
        other.calendar = Calendar(identifier: .buddhist)
        other.calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        let words = (0..<365).map { word(String($0)) }
        first.register(words)
        other.register(words + [word("future", date: "2027-02-01")])
        for day in 1...30 {
            XCTAssertEqual(first.sharedWordID(on: date(day)), other.sharedWordID(on: date(day)))
        }
    }

    func testDecodeAcceptsOptionalDateAndRejectsInvalidDate() throws {
        let valid = """
        [{"id":"a","word":"a","phonetic":"/a/","partOfSpeech":"n.","category":"vocab",
        "definition":"d","example":"e","date":"2026-12-25","links":[{"title":"T","url":"https://x.com"}]}]
        """
        XCTAssertEqual(try WordFeed.decode(Data(valid.utf8)).first?.date, "2026-12-25")
        let invalid = """
        [{"id":"a","word":"a","phonetic":"/a/","partOfSpeech":"n.","category":"vocab",
        "definition":"d","example":"e","date":"12/25/2026","links":[{"title":"T","url":"https://x.com"}]}]
        """
        XCTAssertThrowsError(try WordFeed.decode(Data(invalid.utf8)))
    }
}

final class TimeZoneStreakTests: XCTestCase {
    private let words = WordFeed.bundled(in: Bundle(for: AppModel.self))

    private func calendar(_ zone: String) -> Calendar {
        var result = Calendar(identifier: .gregorian)
        result.timeZone = TimeZone(identifier: zone)!
        return result
    }

    private func date(_ zone: String, _ day: Int, _ hour: Int = 9) -> Date {
        calendar(zone).date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    /// Learns on 19, 20 and 21 December in one time zone.
    private func threeDays(in zone: String) -> (engine: QueueEngine, state: QueueState) {
        var engine = QueueEngine(calendar: calendar(zone))
        var state = engine.seeded(words: words, now: date(zone, 19))
        for day in 19...21 {
            engine.rollover(&state, now: date(zone, day))
            engine.learn(&state, now: date(zone, day))
        }
        XCTAssertEqual(state.streak, 3)
        return (engine, state)
    }

    func testStreakContinuesTheDayAfterTravel() {
        let trips = [
            ("America/Los_Angeles", "America/New_York"), ("America/New_York", "America/Los_Angeles"),
            ("America/Los_Angeles", "Asia/Tokyo"), ("Asia/Tokyo", "America/Los_Angeles")
        ]
        for (home, away) in trips {
            for keepsDate in [true, false] {
                // Files saved before this field existed can only be matched to the nearest midnight.
                if !keepsDate, home == "Asia/Tokyo" || away == "Asia/Tokyo" { continue }
                var (engine, state) = threeDays(in: home)
                if !keepsDate { state.currentDropDate = nil }
                engine.calendar = calendar(away)
                engine.rollover(&state, now: date(away, 22))
                XCTAssertEqual(state.streak, 3, "\(home) to \(away)")
                XCTAssertFalse(state.isCurrentLearned, "\(home) to \(away)")
                engine.learn(&state, now: date(away, 22))
                XCTAssertEqual(state.streak, 4, "\(home) to \(away)")
                XCTAssertEqual(state.learnedDays, ["2026-12-19", "2026-12-20", "2026-12-21", "2026-12-22"])
            }
        }
    }

    func testMissedDayAfterTravelStillResetsStreak() {
        var (engine, state) = threeDays(in: "America/New_York")
        engine.calendar = calendar("America/Los_Angeles")
        engine.rollover(&state, now: date("America/Los_Angeles", 23))
        XCTAssertEqual(state.streak, 0)
        XCTAssertEqual(state.bestStreak, 3)
    }

    func testCrossingTheDateLineKeepsCreditForTheNextLocalDrop() {
        var (engine, state) = threeDays(in: "Asia/Tokyo")
        let honolulu = "Pacific/Honolulu"
        engine.calendar = calendar(honolulu)
        engine.rollover(&state, now: date(honolulu, 20, 15))
        XCTAssertEqual(state.currentID, engine.sharedWordID(on: date(honolulu, 20)))
        XCTAssertTrue(state.isCurrentLearned)
        XCTAssertEqual(state.streak, 2)
        XCTAssertEqual(state.bestStreak, 3)

        engine.rollover(&state, now: date(honolulu, 21, 7))
        XCTAssertTrue(state.isCurrentLearned)
        XCTAssertEqual(state.streak, 3)
    }

    func testSkippedWordStaysSkippedAfterTravel() {
        let home = "America/Los_Angeles"
        var engine = QueueEngine(calendar: calendar(home))
        var state = engine.seeded(words: words, now: date(home, 21))
        engine.skip(&state, now: date(home, 21))
        let fallback = state.currentID
        engine.calendar = calendar("America/New_York")
        engine.rollover(&state, now: date("America/New_York", 21, 21))
        XCTAssertEqual(state.currentID, fallback)
    }
}

final class FeedSyncFallbackTests: XCTestCase {
    override func tearDown() {
        MockFeedURLProtocol.handler = nil
        super.tearDown()
    }

    func makeSync(cache: URL, defaults: UserDefaults) -> FeedSync {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockFeedURLProtocol.self]
        var sync = FeedSync(defaults: defaults, session: URLSession(configuration: config), cacheURL: cache)
        sync.pagesURL = URL(string: "https://pages.example.test/words.json")!
        sync.fallbackURL = URL(string: "https://raw.example.test/words.json")!
        return sync
    }

    func isolatedDefaults() -> UserDefaults {
        let suite = "feedsync.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    func validFeedJSON(id: String = "remote") -> Data {
        Data("""
        [{"id":"\(id)","word":"\(id)","phonetic":"/a/","partOfSpeech":"n.","category":"vocab",
        "definition":"d","example":"e","links":[{"title":"T","url":"https://example.com"}]}]
        """.utf8)
    }

    func testFallsBackToRawGitHubWhenPagesFails() async throws {
        let cache = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let sync = makeSync(cache: cache, defaults: isolatedDefaults())
        MockFeedURLProtocol.handler = { request in
            if request.url?.host == "pages.example.test" {
                throw URLError(.notConnectedToInternet)
            }
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: ["ETag": "\"v1\""])!
            return (response, self.validFeedJSON())
        }
        let words = await sync.fetch(now: Date())
        XCTAssertEqual(words.map(\.id), ["remote"])
        XCTAssertEqual(sync.cached().map(\.id), ["remote"])
    }

    func testNetworkAndDecodeErrorsLeaveBundledCatalogAvailable() async throws {
        let cache = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let previous = validFeedJSON(id: "cached")
        try previous.write(to: cache)
        let sync = makeSync(cache: cache, defaults: isolatedDefaults())
        MockFeedURLProtocol.handler = { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, Data("not-json".utf8))
        }
        let fetched = await sync.fetch(now: Date())
        XCTAssertTrue(fetched.isEmpty)
        XCTAssertEqual(sync.cached().map(\.id), ["cached"])
        let bundled = WordFeed.bundled(in: Bundle(for: AppModel.self))
        XCTAssertGreaterThanOrEqual(bundled.count, 30)
        XCTAssertEqual(WordFeed.merging(bundled, with: sync.cached()).first?.id, bundled.first?.id)
    }

    func testEmptyRemoteDoesNotOverwriteValidCache() async throws {
        let cache = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try validFeedJSON(id: "cached").write(to: cache)
        let sync = makeSync(cache: cache, defaults: isolatedDefaults())
        MockFeedURLProtocol.handler = { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, Data("[]".utf8))
        }
        let fetched = await sync.fetch(now: Date())
        XCTAssertTrue(fetched.isEmpty)
        XCTAssertEqual(try WordFeed.decode(Data(contentsOf: cache)).map(\.id), ["cached"])
    }

    func testNotModifiedKeepsCacheAndSendsConditionalHeaders() async throws {
        let cache = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try validFeedJSON(id: "cached").write(to: cache)
        let defaults = isolatedDefaults()
        defaults.set("\"abc\"", forKey: "feedSync.etag.https://pages.example.test/words.json")
        defaults.set("Wed, 21 Oct 2015 07:28:00 GMT", forKey: "feedSync.modified.https://pages.example.test/words.json")
        let sync = makeSync(cache: cache, defaults: defaults)
        var sawConditional = false
        MockFeedURLProtocol.handler = { request in
            if request.url?.host == "pages.example.test" {
                sawConditional = request.value(forHTTPHeaderField: "If-None-Match") == "\"abc\""
                    && request.value(forHTTPHeaderField: "If-Modified-Since") == "Wed, 21 Oct 2015 07:28:00 GMT"
                let response = HTTPURLResponse(url: request.url!, statusCode: 304, httpVersion: nil, headerFields: nil)!
                return (response, Data())
            }
            throw URLError(.badServerResponse)
        }
        let words = await sync.fetch(now: Date())
        XCTAssertTrue(sawConditional)
        XCTAssertEqual(words.map(\.id), ["cached"])
    }

    @MainActor
    func testAppModelKeepsBundledWordsWhenSyncFails() async {
        let bundled = WordFeed.bundled(in: Bundle(for: AppModel.self))
        let cache = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let sync = makeSync(cache: cache, defaults: isolatedDefaults())
        MockFeedURLProtocol.handler = { _ in throw URLError(.notConnectedToInternet) }
        let store = ProgressStore(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let model = AppModel(words: bundled, store: store, sync: sync)
        let today = model.today
        await model.syncFeed()
        XCTAssertEqual(model.today, today)
        XCTAssertNotNil(model.today)
        XCTAssertTrue(bundled.contains { $0.id == model.today?.id })
    }
}

final class MockFeedURLProtocol: URLProtocol {
    static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override static func canInit(with request: URLRequest) -> Bool { true }
    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.unknown))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
