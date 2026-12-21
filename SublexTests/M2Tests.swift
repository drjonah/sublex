import XCTest
@testable import Sublex

final class WordFeedM2Tests: XCTestCase {
    func testExpandedFeedDecodesWithValidFields() throws {
        let url = Bundle(for: AppModel.self).url(forResource: "words", withExtension: "json")
        let data = try Data(contentsOf: XCTUnwrap(url))
        let list = try WordFeed.decode(data)
        XCTAssertGreaterThanOrEqual(list.count, 65)

        var ids = Set<String>()
        var names = Set<String>()
        for word in list {
            XCTAssertFalse(word.id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            XCTAssertFalse(word.word.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            XCTAssertFalse(word.phonetic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            XCTAssertFalse(word.partOfSpeech.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            XCTAssertFalse(word.definition.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            XCTAssertFalse(word.example.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            XCTAssertFalse(word.links.isEmpty)
            XCTAssertTrue(ids.insert(word.id).inserted, "duplicate id \(word.id)")
            XCTAssertTrue(names.insert(word.word.lowercased()).inserted, "duplicate word \(word.word)")
            if word.category == .culture {
                XCTAssertEqual(word.partOfSpeech, "CULTURE")
            }
            for link in word.links {
                XCTAssertFalse(link.title.isEmpty)
                XCTAssertEqual(link.url.scheme, "https")
                XCTAssertFalse(link.url.host?.isEmpty ?? true)
            }
        }
        XCTAssertTrue(list.contains { $0.category == .vocab })
        XCTAssertTrue(list.contains { $0.category == .culture })
    }
}

final class ListsCRUDTests: XCTestCase {
    func tempStore() -> ListsStore {
        ListsStore(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json"))
    }

    func words() -> [Word] {
        [
            Word(id: "laconic", word: "laconic", phonetic: "/l/", partOfSpeech: "adj.", category: .vocab,
                 definition: "Using very few words.", example: "e", links: []),
            Word(id: "kayfabe", word: "kayfabe", phonetic: "/k/", partOfSpeech: "CULTURE", category: .culture,
                 definition: "Staged as real.", example: "e", links: [])
        ]
    }

    @MainActor
    func makeModel(store: ListsStore) -> AppModel {
        let progress = ProgressStore(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json"))
        let suite = "m2.lists.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return AppModel(words: words(), store: progress, listsStore: store, settingsStore: SettingsStore(defaults: defaults))
    }

    @MainActor
    func testCreateRenameDeleteAddRemoveAndExport() {
        let store = tempStore()
        let model = makeModel(store: store)
        let created = model.createList(named: "  Jonah's Favorites  ")
        XCTAssertEqual(created?.name, "Jonah's Favorites")
        XCTAssertEqual(model.lists.count, 1)

        let id = created!.id
        model.addWord("laconic", to: id)
        model.addWord("kayfabe", to: id)
        model.addWord("laconic", to: id)
        XCTAssertEqual(model.lists[0].wordIDs, ["laconic", "kayfabe"])
        XCTAssertTrue(model.isSaved("laconic"))

        model.renameList(id, to: "Megan's Favorites")
        XCTAssertEqual(model.lists[0].name, "Megan's Favorites")

        let export = model.exportText(for: model.lists[0])
        XCTAssertTrue(export.contains("Megan's Favorites"))
        XCTAssertTrue(export.contains("2 words"))
        XCTAssertTrue(export.contains("laconic"))
        XCTAssertTrue(export.contains("Using very few words."))
        XCTAssertTrue(export.contains("kayfabe"))

        model.removeWord("laconic", from: id)
        XCTAssertEqual(model.lists[0].wordIDs, ["kayfabe"])
        XCTAssertFalse(model.isSaved("laconic"))
        XCTAssertTrue(model.exportText(for: model.lists[0]).contains("1 word"))

        model.deleteList(id)
        XCTAssertTrue(model.lists.isEmpty)
        XCTAssertFalse(model.isSaved("kayfabe"))
    }

    @MainActor
    func testListsPersistenceRoundTrip() {
        let store = tempStore()
        let model = makeModel(store: store)
        let list = model.createList(named: "Jonah's Favorites")!
        model.addWord("laconic", to: list.id)

        let reloaded = store.load()
        XCTAssertEqual(reloaded.lists.count, 1)
        XCTAssertEqual(reloaded.lists[0].name, "Jonah's Favorites")
        XCTAssertEqual(reloaded.lists[0].wordIDs, ["laconic"])

        let model2 = makeModel(store: store)
        XCTAssertEqual(model2.lists.first?.wordIDs, ["laconic"])
    }
}

final class HistorySearchTests: XCTestCase {
    let catalog: [String: Word] = [
        "laconic": Word(id: "laconic", word: "laconic", phonetic: "", partOfSpeech: "adj.", category: .vocab,
                        definition: "Using very few words; brief and to the point.", example: "e", links: []),
        "kayfabe": Word(id: "kayfabe", word: "kayfabe", phonetic: "", partOfSpeech: "CULTURE", category: .culture,
                        definition: "Tacit agreement to treat a staged persona as real.", example: "e", links: []),
        "eschew": Word(id: "eschew", word: "eschew", phonetic: "", partOfSpeech: "v.", category: .vocab,
                       definition: "Deliberately avoid using; abstain from.", example: "e", links: [])
    ]

    func date(_ day: Int) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal.date(from: DateComponents(year: 2026, month: 12, day: day, hour: 9))!
    }

    func testSearchByWordDefinitionCaseAndOrder() {
        let learned = ["laconic": date(20), "kayfabe": date(19), "eschew": date(18)]
        let all = HistoryBank.entries(learned: learned, words: catalog)
        XCTAssertEqual(all.map(\.word.id), ["laconic", "kayfabe", "eschew"])

        XCTAssertEqual(HistoryBank.entries(learned: learned, words: catalog, query: "LACONIC").map(\.word.id), ["laconic"])
        XCTAssertEqual(HistoryBank.entries(learned: learned, words: catalog, query: "staged").map(\.word.id), ["kayfabe"])
        XCTAssertEqual(HistoryBank.entries(learned: learned, words: catalog, query: "BRIEF").map(\.word.id), ["laconic"])
        XCTAssertTrue(HistoryBank.entries(learned: learned, words: catalog, query: "zzzz").isEmpty)
    }

    func testSkippedWordsExcludedFromLearnedHistory() {
        var engine = QueueEngine()
        var state = engine.seeded(words: Array(catalog.values), now: date(20))
        let skipped = state.currentID!
        engine.skip(&state)
        XCTAssertTrue(state.skipped.contains(skipped))
        engine.learn(&state, now: date(20))
        let entries = HistoryBank.entries(learned: state.learned, words: catalog)
        XCTAssertFalse(entries.contains { $0.word.id == skipped })
        XCTAssertEqual(entries.count, 1)
    }
}

final class SettingsAndMixTests: XCTestCase {
    func mixedWords() -> [Word] {
        [
            Word(id: "v0", word: "v0", phonetic: "", partOfSpeech: "adj.", category: .vocab, definition: "d", example: "e", links: []),
            Word(id: "c0", word: "c0", phonetic: "", partOfSpeech: "CULTURE", category: .culture, definition: "d", example: "e", links: []),
            Word(id: "v1", word: "v1", phonetic: "", partOfSpeech: "n.", category: .vocab, definition: "d", example: "e", links: []),
            Word(id: "c1", word: "c1", phonetic: "", partOfSpeech: "CULTURE", category: .culture, definition: "d", example: "e", links: []),
            Word(id: "v2", word: "v2", phonetic: "", partOfSpeech: "v.", category: .vocab, definition: "d", example: "e", links: [])
        ]
    }

    func testSettingsPersistenceRoundTrip() {
        let suite = "m2.settings.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let store = SettingsStore(defaults: defaults)

        var settings = AppSettings.default
        settings.appearance = .dark
        settings.dropHour = 8
        settings.dropMinute = 30
        settings.wordMix = .culture
        settings.nudgeIntensity = .relentless
        settings.quietStartHour = 21
        settings.quietEndHour = 6
        settings.widgetDisplay = .wordOnly
        store.save(settings)

        let loaded = store.load()
        XCTAssertEqual(loaded, settings)
        XCTAssertEqual(defaults.string(forKey: AppearanceMode.storageKey), "dark")
        defaults.removePersistentDomain(forName: suite)
    }

    func testWordMixFiltersQueue() {
        var engine = QueueEngine()
        engine.register(mixedWords())

        engine.mix = .vocab
        var vocabState = engine.seeded(words: mixedWords(), now: Date())
        XCTAssertEqual(vocabState.currentID, "v0")
        engine.skip(&vocabState)
        XCTAssertEqual(vocabState.currentID, "v1")
        engine.learn(&vocabState, now: Date())
        XCTAssertEqual(vocabState.currentID, "v1")

        engine.mix = .culture
        var cultureState = engine.seeded(words: mixedWords(), now: Date())
        XCTAssertEqual(cultureState.currentID, "c0")
        engine.skip(&cultureState)
        XCTAssertEqual(cultureState.currentID, "c1")

        engine.mix = .both
        var bothState = engine.seeded(words: mixedWords(), now: Date())
        XCTAssertEqual(bothState.currentID, "v0")
        engine.skip(&bothState)
        XCTAssertEqual(bothState.currentID, "c0")
    }

    @MainActor
    func testAppModelMixChangeRealignsToday() {
        let progress = ProgressStore(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json"))
        let lists = ListsStore(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json"))
        let suite = "m2.mix.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let model = AppModel(words: mixedWords(), store: progress, listsStore: lists, settingsStore: SettingsStore(defaults: defaults))
        XCTAssertEqual(model.today?.id, "v0")
        model.setWordMix(.culture)
        XCTAssertEqual(model.today?.id, "c0")
        XCTAssertFalse(model.state.skipped.contains("v0"))
        XCTAssertTrue(model.state.unseen.contains("v0"))
        model.setWordMix(.vocab)
        XCTAssertEqual(model.today?.category, .vocab)
        defaults.removePersistentDomain(forName: suite)
    }

    @MainActor
    func testAppModelSettingsPersistAcrossReload() {
        let progressURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        let listsURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        let suite = "m2.reload.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let settingsStore = SettingsStore(defaults: defaults)
        let model = AppModel(words: mixedWords(), store: ProgressStore(fileURL: progressURL),
                             listsStore: ListsStore(fileURL: listsURL), settingsStore: settingsStore)
        model.setAppearance(.light)
        model.setNudgeIntensity(.gentle)
        model.setWidgetDisplay(.wordOnly)
        model.setWordMix(.vocab)

        let model2 = AppModel(words: mixedWords(), store: ProgressStore(fileURL: progressURL),
                              listsStore: ListsStore(fileURL: listsURL), settingsStore: settingsStore)
        XCTAssertEqual(model2.settings.appearance, .light)
        XCTAssertEqual(model2.settings.nudgeIntensity, .gentle)
        XCTAssertEqual(model2.settings.widgetDisplay, .wordOnly)
        XCTAssertEqual(model2.settings.wordMix, .vocab)
        XCTAssertEqual(model2.today?.category, .vocab)
        defaults.removePersistentDomain(forName: suite)
    }
}
