import AVFoundation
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

        while let id = session.currentID, id != first {
            session.gotIt(records: &records, now: date(21))
        }
        XCTAssertEqual(session.currentID, first)
        session.gotIt(records: &records, now: date(21))
        XCTAssertTrue(session.isComplete)
        XCTAssertEqual(records[first]?.lastReviewedAt, date(21))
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
        XCTAssertEqual(session.completedIDs.count, 3)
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
        HistoryBank.entries(
            learned: learned,
            words: catalog,
            query: query,
            filter: filter,
            now: now ?? date(21),
            calendar: calendar
        ).map(\.word.id)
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

final class PronunciationServiceTests: XCTestCase {
    func testUtteranceConfigurationPrefersUSEnglish() {
        let voices = AVSpeechSynthesisVoice.speechVoices()
        let request = PronunciationService.request(for: "laconic", voices: voices)
        XCTAssertEqual(request.text, "laconic")
        XCTAssertEqual(request.rate, AVSpeechUtteranceDefaultSpeechRate)
        XCTAssertFalse(request.language.isEmpty)
        if voices.contains(where: { $0.language.replacingOccurrences(of: "_", with: "-").hasPrefix("en-US") }) {
            XCTAssertTrue(request.language.replacingOccurrences(of: "_", with: "-").hasPrefix("en-US"))
            XCTAssertNotNil(request.voiceIdentifier)
        }
    }

    func testSpeakStopsPriorUtterance() {
        let fake = FakeSynthesizer()
        let service = PronunciationService(synthesizer: fake, voices: { [] })
        service.speak(word: "laconic")
        XCTAssertEqual(fake.spoken, ["laconic"])
        XCTAssertEqual(fake.stopCount, 0)
        fake.isSpeaking = true
        service.speak(word: "kayfabe")
        XCTAssertEqual(fake.stopCount, 1)
        XCTAssertEqual(fake.spoken, ["laconic", "kayfabe"])
        XCTAssertEqual(service.lastRequest?.text, "kayfabe")
    }
}

private final class FakeSynthesizer: SpeechSynthesizing {
    var isSpeaking = false
    var stopCount = 0
    var spoken: [String] = []

    func stopSpeaking(at boundary: AVSpeechBoundary) -> Bool {
        stopCount += 1
        isSpeaking = false
        return true
    }

    func speak(_ utterance: AVSpeechUtterance) {
        spoken.append(utterance.speechString)
        isSpeaking = true
    }
}

final class LockScreenSnapshotTests: XCTestCase {
    func testLockScreenCopyUsesWordAndConciseDefinition() {
        let snapshot = WidgetSnapshot(
            word: "laconic",
            partOfSpeech: "adj.",
            definition: "Using very few words; brief and to the point. Extra clause that should drop.",
            isLearned: false,
            display: .wordAndDefinition,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
        XCTAssertEqual(snapshot.lockScreenInlineText, "laconic")
        XCTAssertEqual(snapshot.lockScreenWord, "laconic")
        XCTAssertEqual(snapshot.lockScreenDefinition, "Using very few words; brief and to the point.")
    }

    func testLongDefinitionIsCapped() {
        let long = String(repeating: "word ", count: 30)
        let snapshot = WidgetSnapshot(
            word: "mellifluous",
            partOfSpeech: "adj.",
            definition: long,
            isLearned: true,
            display: .wordOnly,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
        XCTAssertEqual(snapshot.lockScreenInlineText, "mellifluous")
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
    func testSeedAndResetLocalData() {
        let words = WordFeed.bundled(in: Bundle(for: AppModel.self))
        let progress = ProgressStore(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json"))
        let lists = ListsStore(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json"))
        let reviews = ReviewStore(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json"))
        let model = AppModel(words: words, store: progress, listsStore: lists, reviewStore: reviews)
        model.seedTwoWeeksOfDemoHistory()
        XCTAssertEqual(model.state.learned.count, 14)
        XCTAssertFalse(model.lists.isEmpty)
        model.resetLocalData()
        XCTAssertTrue(model.state.learned.isEmpty)
        XCTAssertTrue(model.lists.isEmpty)
        XCTAssertTrue(model.reviewRecords.isEmpty)
        XCTAssertNotNil(model.today)
    }
}
