import XCTest
@testable import Sublex

final class ReviewSessionTests: XCTestCase {
    func date(_ day: Int) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal.date(from: DateComponents(year: 2026, month: 12, day: day, hour: 9))!
    }

    func testEmptyHistoryYieldsEmptySession() {
        let session = ReviewSession.start(learned: [:], records: [:])
        XCTAssertTrue(session.isEmpty)
        XCTAssertFalse(session.isComplete)
        XCTAssertNil(session.currentID)
        XCTAssertEqual(session.plannedCount, 0)
        XCTAssertTrue(ReviewSession.select(learned: [:], records: [:]).isEmpty)
    }

    func testPriorityPrefersUnreviewedThenMissedThenLeastRecent() {
        let learned = [
            "fresh": date(20),
            "missed": date(18),
            "stale": date(16),
            "recent": date(14),
            "extra": date(12),
            "older": date(10)
        ]
        let records: [String: ReviewRecord] = [
            "missed": ReviewRecord(lastReviewedAt: date(19), missCount: 2),
            "stale": ReviewRecord(lastReviewedAt: date(11), missCount: 0),
            "recent": ReviewRecord(lastReviewedAt: date(20), missCount: 0),
            "extra": ReviewRecord(lastReviewedAt: date(15), missCount: 1),
            "older": ReviewRecord(lastReviewedAt: date(9), missCount: 0)
        ]
        let picked = ReviewSession.select(learned: learned, records: records, limit: 5)
        XCTAssertEqual(picked.first, "fresh")
        XCTAssertEqual(Array(picked.prefix(3)), ["fresh", "missed", "extra"])
        XCTAssertEqual(picked.count, 5)
        XCTAssertFalse(picked.contains("recent"))
    }

    func testForgotRequeuesAndBumpsMissCount() {
        var records: [String: ReviewRecord] = [:]
        var session = ReviewSession.start(
            learned: ["a": date(20), "b": date(19)],
            records: records,
            limit: 2
        )
        let first = session.currentID!
        session.reveal()
        XCTAssertTrue(session.revealed)
        session.forgot(records: &records)
        XCTAssertEqual(records[first]?.missCount, 1)
        XCTAssertTrue(session.missedIDs.contains(first))
        XCTAssertEqual(session.queue.last, first)
        XCTAssertEqual(session.queue.count, 3)
        XCTAssertFalse(session.revealed)
        XCTAssertNotEqual(session.currentID, first)
        XCTAssertEqual(session.progressLabel, "2 of 2")
        XCTAssertEqual(session.progress, 1.0 / 3)

        while let id = session.currentID, id != first {
            session.gotIt(records: &records, now: date(21))
        }
        XCTAssertEqual(session.currentID, first)
        XCTAssertEqual(session.progressLabel, "Retry 1 of 1")
        XCTAssertEqual(session.progress, 2.0 / 3)
        session.gotIt(records: &records, now: date(21))
        XCTAssertTrue(session.isComplete)
        XCTAssertEqual(records[first]?.lastReviewedAt, date(21))
    }

    func testSelectionHandlesLimitsAndBreaksTiesByID() {
        let learned = ["d": date(1), "b": date(1), "a": date(1), "c": date(1)]
        for limit in [-1, 0, 1, 3, 4, 10] {
            let expected = Array(["a", "b", "c", "d"].prefix(max(0, limit)))
            XCTAssertEqual(ReviewSession.select(learned: learned, records: [:], limit: limit), expected)
        }
    }

    func testGotItCompletesSession() {
        var records: [String: ReviewRecord] = [:]
        var session = ReviewSession.start(
            learned: ["a": date(20), "b": date(19), "c": date(18)],
            records: records,
            limit: 5
        )
        XCTAssertEqual(session.plannedCount, 3)
        XCTAssertEqual(session.progressLabel, "1 of 3")
        for day in 21...23 {
            XCTAssertNotNil(session.currentID)
            session.gotIt(records: &records, now: date(day))
        }
        XCTAssertTrue(session.isComplete)
        XCTAssertEqual(records.count, 3)
        XCTAssertEqual(session.progress, 1)
    }
}

final class ArchiveSearchFilterTests: XCTestCase {
    var calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        cal.locale = Locale(identifier: "en_US")
        cal.firstWeekday = 1
        return cal
    }()

    let catalog: [String: Word] = [
        "laconic": Word(id: "laconic", word: "laconic", phonetic: "", partOfSpeech: "adj.", category: .vocab,
                        definition: "Using very few words; brief and to the point.", example: "e", links: []),
        "kayfabe": Word(id: "kayfabe", word: "kayfabe", phonetic: "", partOfSpeech: "CULTURE", category: .culture,
                        definition: "Tacit agreement to treat a staged persona as real.", example: "e", links: []),
        "eschew": Word(id: "eschew", word: "eschew", phonetic: "", partOfSpeech: "v.", category: .vocab,
                       definition: "Deliberately avoid using; abstain from.", example: "e", links: []),
        "sonder": Word(id: "sonder", word: "sonder", phonetic: "", partOfSpeech: "n.", category: .vocab,
                       definition: "The realization that each passerby has a life as vivid as your own.", example: "e", links: [])
    ]

    func date(_ day: Int, month: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 9))!
    }

    var learned: [String: Date] {
        [
            "laconic": date(21),
            "kayfabe": date(20),
            "eschew": date(14),
            "sonder": date(2, month: 11)
        ]
    }

    func entries(query: String = "", filter: HistoryFilter = .all, now: Date? = nil) -> [String] {
        HistoryBank(learned: learned, words: catalog, calendar: calendar)
            .results(query: query, filter: filter, now: now ?? date(21))
            .map(\.word.id)
    }

    func testSearchMatchesWordDefinitionPartOfSpeechAndDate() {
        XCTAssertEqual(entries(query: "LACONIC"), ["laconic"])
        XCTAssertEqual(entries(query: "staged"), ["kayfabe"])
        XCTAssertEqual(entries(query: "noun"), ["sonder"])
        XCTAssertEqual(entries(query: "verb"), ["eschew"])
        XCTAssertEqual(entries(query: "adj"), ["laconic"])
        XCTAssertEqual(entries(query: "culture"), ["kayfabe"])
        XCTAssertEqual(Set(entries(query: "Dec")), Set(["laconic", "kayfabe", "eschew"]))
        XCTAssertEqual(entries(query: "Dec 21"), ["laconic"])
        XCTAssertEqual(entries(query: "December"), ["laconic", "kayfabe", "eschew"])
        XCTAssertEqual(entries(query: "November"), ["sonder"])
        XCTAssertTrue(entries(query: "zzzz").isEmpty)
    }

    func testFilterChipsCombineWithQuery() {
        XCTAssertEqual(entries(filter: .noun), ["sonder"])
        XCTAssertEqual(entries(filter: .verb), ["eschew"])
        XCTAssertEqual(entries(filter: .adjective), ["laconic"])
        XCTAssertEqual(entries(filter: .culture), ["kayfabe"])
        XCTAssertEqual(Set(entries(filter: .thisWeek, now: date(21))), Set(["laconic", "kayfabe"]))
        XCTAssertEqual(Set(entries(filter: .thisMonth, now: date(21))), Set(["laconic", "kayfabe", "eschew"]))
        XCTAssertEqual(entries(query: "Dec", filter: .culture), ["kayfabe"])
        XCTAssertTrue(entries(query: "noun", filter: .verb).isEmpty)
    }
}

final class LockScreenSnapshotTests: XCTestCase {
    func testLockScreenUsesConciseDefinition() {
        let snapshot = WidgetSnapshot(
            word: "laconic",
            partOfSpeech: "adj.",
            definition: "Using very few words; brief and to the point. Extra clause that should drop.",
            isLearned: false,
            display: .wordAndDefinition,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
        XCTAssertEqual(snapshot.lockScreenDefinition, "Using very few words; brief and to the point.")
    }

    func testLongDefinitionIsCapped() {
        let long = String(repeating: "word ", count: 30)
        let snapshot = WidgetSnapshot(
            word: "mellifluous",
            partOfSpeech: "adj.",
            definition: long,
            isLearned: true,
            display: .wordAndDefinition,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
        XCTAssertTrue(snapshot.lockScreenDefinition.hasSuffix("…"))
        XCTAssertLessThanOrEqual(snapshot.lockScreenDefinition.count, 72)
    }
}

final class AppVersionTests: XCTestCase {
    func testVersionFormatting() {
        XCTAssertEqual(AppVersion.label(version: "1.0", build: "1"), "Sublex 1.0 (1)")
        XCTAssertEqual(AppVersion.label(version: nil, build: nil), "Sublex 0 (0)")
        XCTAssertEqual(AppVersion.label(version: "", build: "4"), "Sublex 0 (4)")
    }
}

final class DemoSeedAndListCatalogTests: XCTestCase {
    func testTwoWeekFixtureLearnsFourteenWordsAndLists() {
        let words = WordFeed.bundled(in: Bundle(for: AppModel.self))
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 9))!
        let fixture = DemoSeed.twoWeekFixture(words: words, now: now, calendar: cal)
        XCTAssertEqual(fixture.state.learned.count, 14)
        XCTAssertEqual(fixture.lists.count, 3)
        XCTAssertNotNil(fixture.state.currentID)
        XCTAssertNil(fixture.state.learned[fixture.state.currentID!])
    }

    func testListCatalogSearchAndSort() {
        let lists = [
            WordList(name: "Zed", wordIDs: ["a"], createdAt: Date(timeIntervalSince1970: 10)),
            WordList(name: "Alpha", wordIDs: ["a", "b", "c"], createdAt: Date(timeIntervalSince1970: 30)),
            WordList(name: "Beta notes", wordIDs: ["a", "b"], createdAt: Date(timeIntervalSince1970: 20))
        ]
        XCTAssertEqual(ListCatalog.filtered(lists, query: "", sort: .recent).map(\.name), ["Alpha", "Beta notes", "Zed"])
        XCTAssertEqual(ListCatalog.filtered(lists, query: "", sort: .name).map(\.name), ["Alpha", "Beta notes", "Zed"])
        XCTAssertEqual(ListCatalog.filtered(lists, query: "", sort: .wordCount).map(\.name), ["Alpha", "Beta notes", "Zed"])
        XCTAssertEqual(ListCatalog.filtered(lists, query: "beta", sort: .name).map(\.name), ["Beta notes"])
    }

    @MainActor
    func testSeedDemoHistory() {
        let words = WordFeed.bundled(in: Bundle(for: AppModel.self))
        let model = AppModel(words: words, store: .temporary())
        model.seedTwoWeeksOfDemoHistory()
        XCTAssertEqual(model.state.learned.count, 14)
        XCTAssertFalse(model.lists.isEmpty)
        XCTAssertNotNil(model.today)
    }
}

final class RefinementTests: XCTestCase {
    private var words: [Word] { WordFeed.bundled(in: Bundle(for: AppModel.self)) }
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Chicago")!
        return calendar
    }
    private func date(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }
    private var url: URL { URL.temporaryDirectory.appendingPathComponent(UUID().uuidString) }

    func testLocalDropStaysAtSevenOnBothClockChanges() {
        let engine = QueueEngine(calendar: calendar)
        for (month, day) in [(3, 8), (11, 1)] {
            let drop = date(month, day, 7)
            XCTAssertEqual(engine.nextDrop(after: date(month, day - 1, 18)), drop)
            XCTAssertEqual(engine.dropDay(for: drop.addingTimeInterval(-1)), date(month, day - 1, 0))
            XCTAssertEqual(engine.dropDay(for: drop), date(month, day, 0))
        }
    }

    func testSharedYearAndMisses() {
        var engine = QueueEngine(calendar: calendar)
        let catalog = words
        engine.register(catalog)
        var state = engine.seeded(words: catalog, now: date(1, 1, 8))
        XCTAssertEqual(state.currentID, engine.sharedWordID(on: date(1, 1, 0)))
        let first = state.currentID!
        engine.rollover(&state, now: date(1, 2, 8))
        XCTAssertNotEqual(state.currentID, first)
        XCTAssertEqual(state.missed?[first], date(1, 1, 7))
        XCTAssertEqual(state.currentID, engine.sharedWordID(on: date(1, 2, 0)))
    }

    func testForecastAndRemindersAgreeAcrossMissedDaysAndDST() {
        var engine = QueueEngine(calendar: calendar)
        let catalog = words
        engine.register(catalog)
        let lookup = Dictionary(uniqueKeysWithValues: catalog.map { ($0.id, $0) })
        let start = date(3, 6, 9)
        var state = engine.seeded(words: catalog, now: start)
        engine.learn(&state, now: start)
        let timeline = engine.timeline(state: state, words: lookup, display: .wordOnly, now: start)
        XCTAssertTrue(timeline[0].isLearned)
        XCTAssertEqual(timeline[2].updatedAt, date(3, 8, 7))
        XCTAssertTrue(timeline[2].lockScreenDefinition.isEmpty)
        let reminders = NudgeScheduler.reminders(for: timeline, settings: .default, now: start, calendar: calendar)
        XCTAssertEqual(reminders.first?.date, date(3, 7, 7))
        XCTAssertEqual(reminders.first?.body, timeline[1].word)
        let quiet = AppSettings.default.quietHours
        XCTAssertFalse(reminders.contains { NudgeScheduler.isInQuietHours($0.date, quietHours: quiet, calendar: calendar) })
        XCTAssertLessThanOrEqual(reminders.count, 60)
        engine.rollover(&state, now: date(3, 13, 9))
        XCTAssertEqual(lookup[state.currentID!]?.word, timeline[7].word)
        var off = AppSettings.default
        off.remindersEnabled = false
        XCTAssertTrue(NudgeScheduler.reminders(for: timeline, settings: off, now: start).isEmpty)
    }

    @MainActor
    func testOnlyDailyDropChangesAnAvailableWord() {
        var now = date(1, 2, 9)
        let model = AppModel(words: words, store: ProgressStore(fileURL: url),
                             engine: QueueEngine(calendar: calendar), clock: { now })
        let first = model.today
        now = date(1, 3, 6, 59)
        model.refresh()
        XCTAssertEqual(model.today, first)
        now = date(1, 3, 7)
        model.refresh()
        XCTAssertNotEqual(model.today, first)
        XCTAssertEqual(model.history(filter: .missed).first?.word, first)
        model.learn()
        XCTAssertEqual(model.history().first?.word, model.today)
    }

    @MainActor
    func testCorruptProgressIsNeverOverwritten() throws {
        let path = url
        let broken = Data("incomplete".utf8)
        try broken.write(to: path)
        let model = AppModel(words: words, store: ProgressStore(fileURL: path))
        XCTAssertTrue(model.loadFailed)
        model.refresh()
        model.learn()
        XCTAssertEqual(try Data(contentsOf: path), broken)
    }

    @MainActor
    func testCachedWordSurvivesOfflineLaunchAndMissingCardIsExcluded() throws {
        let catalog = words
        let cache = url
        let sync = FeedSync(cacheURL: cache)
        let extra = catalog.last!
        try JSONEncoder().encode([extra]).write(to: cache)
        let store = ProgressStore(fileURL: url)
        let now = date(12, 24, 9)
        store.save(QueueState(learned: [extra.id: now, "missing": now], currentID: extra.id))
        let model = AppModel(words: Array(catalog.dropLast()), store: store,
                             engine: QueueEngine(calendar: calendar), sync: sync, clock: { now })
        // A legacy assignment cannot override the shared date. Its cached content still belongs in Archive.
        XCTAssertEqual(model.today?.id, "ubiquitous")
        XCTAssertEqual(model.words[extra.id], extra)
        XCTAssertEqual(model.makeReviewSession().queue, [extra.id])
        XCTAssertEqual(model.history().map(\.word), [extra])
    }

    func testReviewRetriesOnlyOncePerWord() {
        var session = ReviewSession.start(learned: ["a": Date(), "b": Date()], records: [:])
        var records = [String: ReviewRecord]()
        for _ in 0..<4 {
            session.reveal()
            session.forgot(records: &records)
            XCTAssertEqual(session.plannedCount, 2)
        }
        XCTAssertTrue(session.isComplete)
        XCTAssertEqual(session.progress, 1)
        XCTAssertEqual(session.missedIDs.count, 2)
    }

    func testIndexCanSearchAFullYearRepeatedly() {
        let catalog = words
        let start = date(1, 1, 9)
        let learned = Dictionary(uniqueKeysWithValues: catalog.enumerated().map {
            ($0.element.id, start.addingTimeInterval(Double($0.offset) * 86400))
        })
        let lookup = Dictionary(uniqueKeysWithValues: catalog.map { ($0.id, $0) })
        let index = HistoryBank(learned: learned, words: lookup, calendar: calendar)
        XCTAssertEqual(index.results().count, catalog.count)
        XCTAssertEqual(index.results(query: "January 12, 2026").first?.word, catalog[11])
        XCTAssertEqual(index.results(query: "12 Jan").first?.word, catalog[11])
        measure {
            for _ in 0..<10 {
                XCTAssertFalse(index.results(query: "Dec").isEmpty)
            }
        }
    }

    func testLegacyPreferencesStillDecode() throws {
        var settings = AppSettings.default
        settings.dropHour = 9
        let data = try JSONEncoder().encode(settings)
        let json = try XCTUnwrap(String(bytes: data, encoding: .utf8))
        XCTAssertFalse(json.contains("remindersEnabled"))
        XCTAssertEqual(try JSONDecoder().decode(AppSettings.self, from: data), settings)
    }
}

extension RefinementTests {
    private func makeDrag(scrolls: Bool = false) -> FlashcardDrag {
        FlashcardDrag(startedAt: .distantPast, scrolls: scrolls)
    }

    private func after(_ seconds: TimeInterval) -> Date {
        Date.distantPast.addingTimeInterval(seconds)
    }

    func testCardFollowsTheFingerInEveryDirection() {
        var drag = makeDrag()
        for point in [CGSize(width: 1, height: 2), CGSize(width: 0, height: -300),
                      CGSize(width: -90, height: 140), CGSize(width: 60, height: 60)] {
            drag.update(point, at: after(0.1))
            XCTAssertEqual(drag.offset, point)
            XCTAssertNil(drag.answer(width: 350))
        }
    }

    func testDraggingBackCancelsOrReversesTheRating() {
        var drag = makeDrag()
        drag.update(CGSize(width: 0, height: 40), at: after(0.1))
        drag.update(CGSize(width: 175, height: 5), at: after(0.2))
        XCTAssertEqual(drag.answer(width: 350), .gotIt)
        drag.update(CGSize(width: 180, height: 185), at: after(0.3))
        XCTAssertNil(drag.answer(width: 350))
        drag.update(CGSize(width: -180, height: 12), at: after(0.4))
        XCTAssertEqual(drag.answer(width: 350), .again)
        drag.update(.zero, at: after(0.5))
        XCTAssertNil(drag.answer(width: 350))
        XCTAssertFalse(drag.isTap)
    }

    func testOnlyAQuickStillTouchIsATap() {
        var tap = makeDrag()
        tap.update(CGSize(width: 2, height: 3), at: after(0.1))
        XCTAssertTrue(tap.isTap)
        tap.update(CGSize(width: 2, height: 3), at: after(FlashcardDrag.holdDuration + 0.05))
        XCTAssertFalse(tap.isTap)

        var moved = makeDrag()
        moved.update(CGSize(width: 0, height: 20), at: after(0.1))
        moved.update(.zero, at: after(0.2))
        XCTAssertFalse(moved.isTap)
    }

    func testLongCardScrollsOnAQuickVerticalDrag() {
        var drag = makeDrag(scrolls: true)
        drag.update(CGSize(width: 1, height: 10), at: after(0.05))
        XCTAssertEqual(drag.phase, .scrolling)
        drag.update(CGSize(width: 185, height: 90), at: after(1))
        XCTAssertEqual(drag.offset, .zero)
        XCTAssertNil(drag.answer(width: 350))
        XCTAssertFalse(drag.isTap)
    }

    func testLongCardMovesAfterAHoldOrASidewaysStart() {
        var held = makeDrag(scrolls: true)
        held.update(.zero, at: after(0))
        XCTAssertEqual(held.phase, .waiting)
        held.update(CGSize(width: 2, height: 60), at: after(FlashcardDrag.holdDuration + 0.05))
        XCTAssertEqual(held.offset, CGSize(width: 2, height: 60))

        var sideways = makeDrag(scrolls: true)
        sideways.update(CGSize(width: 12, height: 3), at: after(0.05))
        sideways.update(CGSize(width: 180, height: 90), at: after(0.2))
        XCTAssertEqual(sideways.offset, CGSize(width: 180, height: 90))
        XCTAssertEqual(sideways.answer(width: 350), .gotIt)
    }

    func testRatedCardLeavesAlongTheThrow() {
        var drag = makeDrag()
        drag.update(CGSize(width: 200, height: 50), at: after(0.2))
        let thrown = drag.exit(.gotIt, width: 320, velocity: CGSize(width: 1000, height: -500))
        XCTAssertEqual(thrown, CGSize(width: 400, height: -50))
        let released = drag.exit(.gotIt, width: 320, velocity: .zero)
        XCTAssertEqual(released, CGSize(width: 400, height: 100))

        drag.update(CGSize(width: -200, height: 50), at: after(0.3))
        let left = drag.exit(.again, width: 320, velocity: CGSize(width: -1000, height: -9000))
        XCTAssertEqual(left, CGSize(width: -400, height: -150))
    }

    func testRatingRequiresHalfTheCardWidthInEitherDirection() {
        for width: CGFloat in [260, 350, 700] {
            let half = width / 2
            XCTAssertEqual(FlashcardAnswer.swipe(x: half, y: 5, width: width), .gotIt)
            XCTAssertEqual(FlashcardAnswer.swipe(x: -half, y: 8, width: width), .again)
            XCTAssertNil(FlashcardAnswer.swipe(x: half - 1, y: 0, width: width))
            XCTAssertNil(FlashcardAnswer.swipe(x: -half + 1, y: 0, width: width))
            XCTAssertNil(FlashcardAnswer.swipe(x: half, y: width, width: width))
        }
    }

    func testRatingBeforeRevealAndRetryAfterReveal() {
        var session = ReviewSession.start(learned: ["a": date(1, 1, 9), "b": date(1, 2, 9)], records: [:])
        var records = [String: ReviewRecord]()
        XCTAssertFalse(session.revealed)
        session.forgot(records: &records)
        XCTAssertEqual(session.currentID, "b")
        XCTAssertFalse(session.revealed)
        session.gotIt(records: &records, now: date(1, 3, 10))
        XCTAssertEqual(session.currentID, "a")
        session.reveal()
        session.gotIt(records: &records, now: date(1, 3, 11))
        XCTAssertTrue(session.isComplete)
        XCTAssertEqual(records["a"]?.missCount, 1)
        XCTAssertEqual(records["b"]?.missCount, 0)
    }

    @MainActor
    func testMissedDayIsArchivedAndBestStreakSurvivesRestart() {
        let store = ProgressStore(fileURL: url)
        var now = date(1, 1, 9)
        let catalog = Array(words.prefix(4))
        var engine = QueueEngine(calendar: calendar)
        engine.register(catalog)
        let model = AppModel(words: catalog, store: store, engine: engine, clock: { now })
        model.learn()
        now = date(1, 2, 7)
        model.refresh()
        model.learn()
        now = date(1, 3, 7)
        model.refresh()
        let missed = model.today!
        XCTAssertEqual(model.streak, 2)
        now = date(1, 4, 6, 59)
        model.refresh()
        XCTAssertEqual(model.streak, 2)
        now = date(1, 4, 7)
        model.refresh()
        XCTAssertEqual(model.streak, 0)
        XCTAssertEqual(model.bestStreak, 2)
        XCTAssertNotEqual(model.today, missed)
        XCTAssertEqual(model.history(filter: .missed).map(\.id), [missed.id])
        XCTAssertEqual(model.history().first?.date, date(1, 3, 7))
        XCTAssertFalse(model.makeReviewSession().queue.contains(missed.id))
        let reopened = AppModel(words: catalog, store: store, engine: engine, clock: { now })
        XCTAssertEqual(reopened.bestStreak, 2)
        XCTAssertEqual(reopened.history(filter: .missed).count, 1)
        reopened.learn()
        XCTAssertEqual(reopened.streak, 1)
        now = date(1, 5, 7)
        reopened.refresh()
        XCTAssertNotEqual(reopened.today, missed)
        XCTAssertEqual(reopened.history(filter: .missed).map(\.id), [missed.id])
        XCTAssertEqual(reopened.today?.id, engine.sharedWordID(on: date(1, 5, 0)))
    }

    func testEachMissIsDatedAcrossDaylightSavingTime() {
        var engine = QueueEngine(calendar: calendar)
        let catalog = Array(words.prefix(8))
        var state = engine.seeded(words: catalog, now: date(3, 7, 9))
        engine.rollover(&state, now: date(3, 10, 9))
        XCTAssertEqual(state.missed?[engine.sharedWordID(on: date(3, 7, 0))!], date(3, 7, 7))
        XCTAssertEqual(state.missed?[engine.sharedWordID(on: date(3, 8, 0))!], date(3, 8, 7))
        XCTAssertEqual(state.missed?[engine.sharedWordID(on: date(3, 9, 0))!], date(3, 9, 7))
        XCTAssertEqual(state.currentID, engine.sharedWordID(on: date(3, 10, 0)))
    }

    func testLegacyStreakBackfillUsesDropDays() throws {
        let engine = QueueEngine(calendar: calendar)
        let old = QueueState(learned: ["a": date(1, 2, 6), "b": date(1, 2, 8), "c": date(1, 3, 7)],
                             currentDropDay: date(1, 6, 0))
        let data = try JSONEncoder().encode(old)
        var state = try JSONDecoder().decode(QueueState.self, from: data)
        engine.rollover(&state, now: date(1, 6, 9))
        XCTAssertEqual(state.bestStreak, 3)
        XCTAssertEqual(state.streak, 0)
    }
}
