import XCTest
@testable import Sublex

final class QueueEngineTests: XCTestCase {
    var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()
    var engine: QueueEngine!

    override func setUp() {
        super.setUp()
        engine = QueueEngine(calendar: cal, dropTime: 7 * 3600)
    }

    func date(_ day: Int, _ hour: Int = 9) -> Date {
        cal.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    func words(_ n: Int = 8) -> [Word] {
        (0..<n).map {
            Word(id: "w\($0)", word: "w\($0)", phonetic: "", partOfSpeech: "adj.", category: .vocab,
                 definition: "d", example: "e", links: [])
        }
    }

    func testBundledJSONDecodes() throws {
        let list = WordFeed.bundled(in: Bundle(for: AppModel.self))
        XCTAssertGreaterThanOrEqual(list.count, 30)
        XCTAssertTrue(list.contains { $0.id == "laconic" && $0.category == .vocab && $0.links.count == 2 })
        XCTAssertTrue(list.contains { $0.id == "kayfabe" && $0.category == .culture })
        XCTAssertEqual(Set(list.map(\.id)).count, list.count)
    }

    func testDecodeSchema() throws {
        let json = """
        [{"id":"a","word":"a","phonetic":"/a/","partOfSpeech":"n.","category":"culture",
        "definition":"d","example":"e","links":[{"title":"T","url":"https://x.com"}]}]
        """
        let w = try WordFeed.decode(Data(json.utf8))
        XCTAssertEqual(w.first?.category, .culture)
        XCTAssertEqual(w.first?.tag, "CULTURE")
    }

    func testLearn() throws {
        var s = engine.seeded(words: words(), now: date(20))
        let today = try XCTUnwrap(s.currentID)
        XCTAssertEqual(today, engine.sharedWordID(on: date(20, 0)))
        engine.learn(&s, now: date(20))
        XCTAssertNotNil(s.learned[today])
        XCTAssertEqual(s.learned[today], date(20))
        XCTAssertTrue(s.isCurrentLearned)
    }

    func testLegacyExclusionsDoNotChangeTheSharedWord() {
        var state = QueueState(unseen: ["w1"], skipped: ["w0"], currentDropDay: date(20, 0))
        engine.appendNew(words(3), to: &state)
        XCTAssertEqual(state.currentID, engine.sharedWordID(on: date(20)))
        XCTAssertFalse(state.unseen.contains("w0"))
        XCTAssertEqual(state.skipped, ["w0"])
    }

    func testStreakIncrementsAndResets() {
        var s = engine.seeded(words: words(), now: date(20))
        engine.learn(&s, now: date(20))
        XCTAssertEqual(s.streak, 1)
        engine.learn(&s, now: date(20, 10))
        XCTAssertEqual(s.streak, 1)
        engine.rollover(&s, now: date(21))
        engine.learn(&s, now: date(21))
        XCTAssertEqual(s.streak, 2)
        engine.rollover(&s, now: date(22))
        engine.rollover(&s, now: date(23))
        XCTAssertEqual(s.streak, 0)
        engine.learn(&s, now: date(23))
        XCTAssertEqual(s.streak, 1)
    }

    @MainActor
    func testMovingDropLaterKeepsStreakOnAssignedDay() {
        var now = date(20, 9)
        let store = ProgressStore(fileURL: URL.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let model = AppModel(words: words(), store: store, engine: engine, clock: { now })
        model.learn()
        now = date(21, 9)
        model.refresh()
        let assigned = model.today
        model.updateSettings { $0.dropHour = 10 }
        model.learn()
        XCTAssertEqual(model.state.lastLearnedDropDay, date(21, 0))
        XCTAssertEqual(model.streak, 2)

        now = date(21, 10)
        model.refresh()
        XCTAssertEqual(model.today, assigned)
        XCTAssertTrue(model.isLearned)
        now = date(22, 10)
        model.refresh()
        model.learn()
        XCTAssertEqual(model.streak, 3)
    }

    func testRolloverBeforeDropTimeKeepsWord() {
        var s = engine.seeded(words: words(), now: date(20))
        let first = s.currentID
        engine.rollover(&s, now: date(21, 6))
        XCTAssertEqual(s.currentID, first)
        engine.rollover(&s, now: date(21, 7))
        XCTAssertEqual(s.currentID, engine.sharedWordID(on: date(21, 0)))
        XCTAssertNotEqual(s.currentID, first)
    }

    func testMissedDayRecordsWordAndRotatesToSharedSchedule() {
        var s = engine.seeded(words: words(), now: date(20))
        let first = s.currentID!
        engine.rollover(&s, now: date(21))
        XCTAssertEqual(s.currentID, engine.sharedWordID(on: date(21, 0)))
        XCTAssertEqual(s.missed?[first], date(20, 7))
        XCTAssertFalse(s.skipped.contains(first))
        engine.rollover(&s, now: date(22))
        XCTAssertEqual(s.currentID, engine.sharedWordID(on: date(22, 0)))
        engine.rollover(&s, now: date(23))
        XCTAssertEqual(s.currentID, engine.sharedWordID(on: date(23, 0)))
    }

    func testLearnedWordLeavesUnseenAndNextDayUsesSharedSchedule() {
        var s = engine.seeded(words: words(), now: date(20))
        let first = s.currentID!
        engine.learn(&s, now: date(20))
        engine.rollover(&s, now: date(21))
        XCTAssertFalse(s.unseen.contains(first))
        XCTAssertEqual(s.currentID, engine.sharedWordID(on: date(21, 0)))
    }

    func testAppendNewKeepsProgress() {
        var s = engine.seeded(words: words(365), now: date(20))
        let first = s.currentID!
        engine.learn(&s, now: date(20))
        engine.appendNew(words(366), to: &s)
        XCTAssertEqual(s.currentID, first)
        XCTAssertNotNil(s.learned[first])
        XCTAssertTrue(s.unseen.contains("w365"))
        XCTAssertFalse(s.unseen.contains(first))
    }

    @MainActor
    func testAppModelPersists() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        let store = ProgressStore(fileURL: url)
        let m = AppModel(words: words(), store: store, engine: engine, clock: { self.date(20) })
        m.learn()
        let m2 = AppModel(words: words(), store: store, engine: engine, clock: { self.date(20) })
        XCTAssertTrue(m2.isLearned)
        XCTAssertEqual(m2.streak, 1)
    }
}
