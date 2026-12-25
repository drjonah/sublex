import SwiftUI
import XCTest
@testable import Sublex

final class WordFeedM2Tests: XCTestCase {
    func testPronunciationGuidesMarkMatchingSyllablesAndStress() throws {
        let words = WordFeed.bundled(in: Bundle(for: AppModel.self))
        XCTAssertFalse(words.isEmpty)
        for word in words {
            let guide = try XCTUnwrap(word.respelling, word.id)
            XCTAssertNotNil(guide.range(of: #"^[a-zA-Z]+([ -][a-zA-Z]+)*$"#, options: .regularExpression), word.id)
            XCTAssertTrue(word.phonetic.hasPrefix("/") && word.phonetic.hasSuffix("/"), word.id)
            let ipa = word.phonetic.dropFirst().dropLast().split(separator: " ")
            let parts = guide.split(separator: " ")
            XCTAssertEqual(ipa.count, parts.count, word.id)
            for (reading, part) in zip(ipa, parts) {
                let syllables = part.split(separator: "-")
                let sounds = reading.split { ".ˌˈ".contains($0) }
                XCTAssertEqual(syllables.count, sounds.count, word.id)
                if syllables.count > 1 {
                    let stress = try XCTUnwrap(reading.firstIndex(of: "ˈ"), word.id)
                    let index = reading[..<stress].split { ".ˌ".contains($0) }.count
                    let capitals = syllables.indices.filter { syllables[$0].uppercased() == syllables[$0] }
                    XCTAssertEqual(capitals, [index], word.id)
                }
            }
        }
    }

    func testPronunciationAndShareTextUseSelectedStyle() throws {
        let words = WordFeed.bundled(in: Bundle(for: AppModel.self))
        let word = try XCTUnwrap(words.first { $0.word == "juxtapose" })
        XCTAssertEqual(word.pronunciation(.simple), "juk-stuh-POHZ")
        XCTAssertEqual(word.pronunciation(.ipa), "/ˌdʒʌk.stəˈpoʊz/")
        XCTAssertTrue(word.shareText(.simple).contains("juk-stuh-POHZ"))
        XCTAssertTrue(word.shareText(.ipa).contains(word.phonetic))
        XCTAssertEqual(words.first { $0.word == "ingenious" }?.respelling, "in-JEE-nee-uhs")
        XCTAssertEqual(words.first { $0.word == "silhouette" }?.respelling, "sil-uh-WET")
    }

    @MainActor
    func testPronunciationFitsNarrowCardsAtAccessibilitySizes() throws {
        let words = WordFeed.bundled(in: Bundle(for: AppModel.self))
        let width: CGFloat = 228
        for style in [PronunciationStyle.simple, .ipa] {
            let longest = try XCTUnwrap(words.max { $0.pronunciation(style).count < $1.pronunciation(style).count })
            let line = PhoneticLine(word: longest, style: style)
                .multilineTextAlignment(.center)
                .dynamicTypeSize(.accessibility3)
            let host = UIHostingController(rootView: line)
            let size = host.sizeThatFits(in: CGSize(width: width, height: 2_000))
            XCTAssertLessThanOrEqual(size.width, width)
            XCTAssertGreaterThan(size.height, 80, "Expected a wrapped guide and a separate label")
        }
    }

    func testLegacyFeedFallsBackToIPAButBlankGuidesAreRejected() throws {
        let current = try XCTUnwrap(WordFeed.bundled(in: Bundle(for: AppModel.self)).first)
        var old = current
        old.respelling = nil
        let cached = try WordFeed.decode(JSONEncoder().encode([old]))
        XCTAssertEqual(cached.first?.pronunciation(.simple), current.phonetic)
        XCTAssertEqual(WordFeed.merging([current], with: cached), [current])
        old.respelling = "  "
        let invalid = try JSONEncoder().encode([old])
        XCTAssertThrowsError(try WordFeed.decode(invalid))
    }

    func testExpandedFeedDecodesWithValidFields() throws {
        let url = Bundle(for: AppModel.self).url(forResource: "words", withExtension: "json")
        let data = try Data(contentsOf: XCTUnwrap(url))
        let list = try WordFeed.decode(data)
        XCTAssertGreaterThanOrEqual(list.count, 365)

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
        ListsStore.temporary()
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
        let progress = ProgressStore.temporary()
        let suite = "m2.lists.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return AppModel(words: words(), store: progress, listsStore: store, settingsStore: SettingsStore(defaults: defaults))
    }

    @MainActor
    func testCreateRenameDeleteAddRemoveAndSearch() {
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

        let list = model.lists[0]
        XCTAssertEqual(model.words(in: list, query: "  LaCO  ").map(\.id), ["laconic"])
        XCTAssertEqual(model.words(in: list, query: "STAGED").map(\.id), ["kayfabe"])
        XCTAssertEqual(model.words(in: list, query: "  ").map(\.id), list.wordIDs)
        XCTAssertTrue(model.words(in: list, query: "absent").isEmpty)

        model.removeWord("laconic", from: id)
        XCTAssertEqual(model.lists[0].wordIDs, ["kayfabe"])
        XCTAssertFalse(model.isSaved("laconic"))
        XCTAssertTrue(model.words(in: model.lists[0], query: "laconic").isEmpty)

        model.deleteList(id)
        XCTAssertTrue(model.lists.isEmpty)
        XCTAssertFalse(model.isSaved("kayfabe"))
    }

    @MainActor
    func testListsPersistenceRoundTrip() throws {
        let store = tempStore()
        let model = makeModel(store: store)
        let list = model.createList(named: "Jonah's Favorites")!
        model.addWord("laconic", to: list.id)

        let reloaded = try XCTUnwrap(store.read())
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
        let bank = HistoryBank(learned: learned, words: catalog)
        let all = bank.results()
        XCTAssertEqual(all.map(\.word.id), ["laconic", "kayfabe", "eschew"])

        XCTAssertEqual(bank.results(query: "LACONIC").map(\.word.id), ["laconic"])
        XCTAssertEqual(bank.results(query: "staged").map(\.word.id), ["kayfabe"])
        XCTAssertEqual(bank.results(query: "BRIEF").map(\.word.id), ["laconic"])
        XCTAssertTrue(bank.results(query: "zzzz").isEmpty)
    }

    func testUnlearnedWordIsExcludedFromLearnedHistory() {
        var engine = QueueEngine()
        let state = engine.seeded(words: Array(catalog.values), now: date(20))
        XCTAssertTrue(HistoryBank(learned: state.learned, words: catalog).results().isEmpty)
    }
}

final class SettingsTests: XCTestCase {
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

    func testTimesAndTogglesUpdateStoredFields() {
        var settings = AppSettings.default
        settings.dropTimeDate = Calendar.current.date(bySettingHour: 9, minute: 45, second: 0, of: Date())!
        settings.quietStartDate = Calendar.current.date(bySettingHour: 21, minute: 15, second: 0, of: Date())!
        settings.quietEndDate = Calendar.current.date(bySettingHour: 6, minute: 30, second: 0, of: Date())!
        XCTAssertEqual(settings.dropTimeInterval, TimeInterval(9 * 3600 + 45 * 60))
        XCTAssertEqual(settings.quietHours, QuietHours(startHour: 21, startMinute: 15, endHour: 6, endMinute: 30))

        XCTAssertTrue(settings.showsDynamicIsland)
        XCTAssertTrue(settings.usesGameCenter)
        settings.showsDynamicIsland = false
        settings.usesGameCenter = false
        XCTAssertEqual(settings.dynamicIslandEnabled, false)
        XCTAssertEqual(settings.gameCenterEnabled, false)
    }

    @MainActor
    func testControlsUpdatePreferences() {
        let model = AppModel(words: mixedWords(), store: .temporary())
        model.binding(\.nudgeIntensity).wrappedValue = .relentless
        XCTAssertEqual(model.settings.nudgeIntensity, .relentless)
        XCTAssertEqual(model.binding(\.nudgeIntensity).wrappedValue, .relentless)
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
        XCTAssertEqual(model.pronunciationStyle, .simple)
        model.pronunciationStyle = .ipa
        model.updateSettings {
            $0.appearance = .light
            $0.nudgeIntensity = .gentle
            $0.widgetDisplay = .wordOnly
        }
        let assigned = model.today?.id
        XCTAssertEqual(model.today?.id, assigned)

        let model2 = AppModel(words: mixedWords(), store: ProgressStore(fileURL: progressURL),
                              listsStore: ListsStore(fileURL: listsURL), settingsStore: settingsStore)
        XCTAssertEqual(model2.settings.appearance, .light)
        XCTAssertEqual(model2.pronunciationStyle, .ipa)
        XCTAssertEqual(model2.settings.nudgeIntensity, .gentle)
        XCTAssertEqual(model2.settings.widgetDisplay, .wordOnly)
        XCTAssertEqual(model2.today?.id, assigned)
        defaults.removePersistentDomain(forName: suite)
    }
}
