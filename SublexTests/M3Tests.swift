import XCTest
@testable import Sublex

final class NudgeSchedulerTests: XCTestCase {
    var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    let overnight = QuietHours(startHour: 22, startMinute: 0, endHour: 7, endMinute: 0)
    let daytime = QuietHours(startHour: 12, startMinute: 0, endHour: 15, endMinute: 0)

    func date(_ hour: Int, _ minute: Int = 0, day: Int = 21) -> Date {
        cal.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    func hours(_ triggers: [NudgeTrigger]) -> [Int] {
        triggers.map { cal.component(.hour, from: $0.date) }
    }

    func schedule(
        now: Date,
        intensity: NudgeIntensity,
        quiet: QuietHours? = nil,
        learned: Bool = false,
        dropHour: Int = 7
    ) -> [NudgeTrigger] {
        NudgeScheduler.triggers(
            now: now,
            dropHour: dropHour,
            dropMinute: 0,
            intensity: intensity,
            quietHours: quiet ?? overnight,
            isLearnedToday: learned,
            calendar: cal
        )
    }

    func testGentleSchedulesMorningDropOnly() {
        let triggers = schedule(now: date(6), intensity: .gentle)
        XCTAssertEqual(hours(triggers), [7])
        XCTAssertTrue(triggers[0].isDrop)
        XCTAssertTrue(schedule(now: date(8), intensity: .gentle).isEmpty)
    }

    func testNormalAddsTwoFollowUps() {
        let triggers = schedule(now: date(6), intensity: .normal)
        XCTAssertEqual(hours(triggers), [7, 10, 14])
        XCTAssertEqual(triggers.map(\.isDrop), [true, false, false])
        XCTAssertEqual(hours(schedule(now: date(11), intensity: .normal)), [14])
    }

    func testRelentlessRepeatsEveryTwoHoursUntilQuiet() {
        let triggers = schedule(now: date(6), intensity: .relentless)
        XCTAssertEqual(hours(triggers), [7, 9, 11, 13, 15, 17, 19, 21])
        XCTAssertTrue(triggers[0].isDrop)
        XCTAssertFalse(triggers.dropFirst().contains(where: \.isDrop))
    }

    func testOvernightQuietHoursWrapAround() {
        XCTAssertTrue(NudgeScheduler.isInQuietHours(date(23), quietHours: overnight, calendar: cal))
        XCTAssertTrue(NudgeScheduler.isInQuietHours(date(6), quietHours: overnight, calendar: cal))
        XCTAssertFalse(NudgeScheduler.isInQuietHours(date(7), quietHours: overnight, calendar: cal))
        XCTAssertFalse(NudgeScheduler.isInQuietHours(date(21, 59), quietHours: overnight, calendar: cal))
        XCTAssertTrue(NudgeScheduler.isInQuietHours(date(22), quietHours: overnight, calendar: cal))

        let eveningDrop = schedule(now: date(19), intensity: .relentless, dropHour: 20)
        XCTAssertEqual(hours(eveningDrop), [20])
        XCTAssertFalse(hours(eveningDrop).contains(22))
        XCTAssertFalse(hours(eveningDrop).contains(0))
    }

    func testDaytimeQuietHoursSkipInteriorNudges() {
        XCTAssertTrue(NudgeScheduler.isInQuietHours(date(12), quietHours: daytime, calendar: cal))
        XCTAssertTrue(NudgeScheduler.isInQuietHours(date(14), quietHours: daytime, calendar: cal))
        XCTAssertFalse(NudgeScheduler.isInQuietHours(date(15), quietHours: daytime, calendar: cal))
        XCTAssertFalse(NudgeScheduler.isInQuietHours(date(11), quietHours: daytime, calendar: cal))

        let normal = schedule(now: date(6), intensity: .normal, quiet: daytime)
        XCTAssertEqual(hours(normal), [7, 10])

        let relentless = schedule(now: date(6), intensity: .relentless, quiet: daytime)
        XCTAssertEqual(hours(relentless), [7, 9, 11, 15, 17, 19, 21, 23])
    }

    func testLearnedTodayYieldsNoNudges() {
        XCTAssertTrue(schedule(now: date(6), intensity: .gentle, learned: true).isEmpty)
        XCTAssertTrue(schedule(now: date(6), intensity: .normal, learned: true).isEmpty)
        XCTAssertTrue(schedule(now: date(6), intensity: .relentless, learned: true).isEmpty)
    }
}

final class WidgetSnapshotTests: XCTestCase {
    func testCodableRoundTrip() throws {
        let snapshot = WidgetSnapshot(
            word: "laconic",
            partOfSpeech: "adj.",
            definition: "Using very few words; brief and to the point.",
            isLearned: false,
            display: .wordAndDefinition,
            updatedAt: Date(timeIntervalSince1970: 1_800_000_000)
        )
        let data = try JSONEncoder().encode(snapshot)
        let decoded = try JSONDecoder().decode(WidgetSnapshot.self, from: data)
        XCTAssertEqual(decoded, snapshot)
    }

    func testWordAndDefinitionVersusWordOnly() {
        let word = Word(
            id: "laconic", word: "laconic", phonetic: "/l/", partOfSpeech: "adj.",
            category: .vocab, definition: "Using very few words; brief and to the point.",
            example: "e", links: []
        )
        let full = WidgetSnapshot.make(word: word, isLearned: false, display: .wordAndDefinition)
        XCTAssertTrue(full.showsDefinition)
        XCTAssertEqual(full.word, "laconic")
        XCTAssertEqual(full.partOfSpeech, "adj.")
        XCTAssertEqual(full.definition, word.definition)

        let compact = WidgetSnapshot.make(word: word, isLearned: true, display: .wordOnly)
        XCTAssertFalse(compact.showsDefinition)
        XCTAssertTrue(compact.isLearned)
        XCTAssertEqual(compact.word, "laconic")
    }

    func testSharedStorePersistence() {
        let suite = "m3.widget.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let store = WidgetSnapshotStore(defaults: defaults)

        XCTAssertNil(store.load())
        let snapshot = WidgetSnapshot.make(
            word: Word(id: "kayfabe", word: "kayfabe", phonetic: "", partOfSpeech: "CULTURE",
                       category: .culture, definition: "Staged as real.", example: "e", links: []),
            isLearned: false,
            display: .wordOnly,
            now: Date(timeIntervalSince1970: 42)
        )
        store.save(snapshot)
        XCTAssertEqual(store.load(), snapshot)
        XCTAssertEqual(WidgetSnapshotStore(defaults: defaults).load()?.display, .wordOnly)
        defaults.removePersistentDomain(forName: suite)
    }

    @MainActor
    func testAppModelWritesSnapshotOnLearnAndDisplayChange() {
        let progress = ProgressStore(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json"))
        let suite = "m3.model.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let widgetSuite = "m3.model.widget.\(UUID().uuidString)"
        let widgetDefaults = UserDefaults(suiteName: widgetSuite)!
        widgetDefaults.removePersistentDomain(forName: widgetSuite)
        let widgetStore = WidgetSnapshotStore(defaults: widgetDefaults)

        let words = [
            Word(id: "laconic", word: "laconic", phonetic: "", partOfSpeech: "adj.", category: .vocab,
                 definition: "Using very few words.", example: "e", links: [])
        ]
        let model = AppModel(
            words: words,
            store: progress,
            settingsStore: SettingsStore(defaults: defaults),
            widgetStore: widgetStore
        )
        XCTAssertEqual(widgetStore.load()?.word, "laconic")
        XCTAssertEqual(widgetStore.load()?.isLearned, false)
        XCTAssertEqual(widgetStore.load()?.showsDefinition, true)

        model.learn()
        XCTAssertEqual(widgetStore.load()?.isLearned, true)

        model.setWidgetDisplay(.wordOnly)
        XCTAssertEqual(widgetStore.load()?.display, .wordOnly)
        XCTAssertEqual(widgetStore.load()?.showsDefinition, false)

        defaults.removePersistentDomain(forName: suite)
        widgetDefaults.removePersistentDomain(forName: widgetSuite)
    }
}

final class WordsJSONIntegrityTests: XCTestCase {
    func testBundledWordsDecodeWithUniqueIDsAndSources() throws {
        let url = Bundle(for: AppModel.self).url(forResource: "words", withExtension: "json")
        let data = try Data(contentsOf: XCTUnwrap(url))
        let list = try WordFeed.decode(data)
        XCTAssertFalse(list.isEmpty)

        var ids = Set<String>()
        var sawVocab = false
        var sawCulture = false
        for word in list {
            XCTAssertFalse(word.id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            XCTAssertTrue(ids.insert(word.id).inserted, "duplicate id \(word.id)")
            XCTAssertFalse(word.definition.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, word.id)
            XCTAssertFalse(word.links.isEmpty, "missing sources for \(word.id)")
            for link in word.links {
                XCTAssertFalse(link.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                XCTAssertFalse(link.url.absoluteString.isEmpty)
            }
            if word.category == .vocab { sawVocab = true }
            if word.category == .culture { sawCulture = true }
        }
        XCTAssertTrue(sawVocab)
        XCTAssertTrue(sawCulture)
        XCTAssertEqual(ids.count, list.count)
    }
}
