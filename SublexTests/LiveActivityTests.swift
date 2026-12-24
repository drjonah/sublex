import XCTest
@testable import Sublex

final class LiveActivityContentStateTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private var date: Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 9))!
    }

    private let laconic = Word(
        id: "laconic",
        word: "laconic",
        phonetic: "/ləˈkɑ.nɪk/",
        partOfSpeech: "adj.",
        category: .vocab,
        definition: "Using very few words; brief and to the point. Extra clause that should drop.",
        example: "e",
        links: []
    )

    func testContentStateMapsWordFields() {
        let state = SublexWordAttributes.ContentState.make(
            word: laconic,
            isLearned: false,
            date: date,
            calendar: calendar
        )
        XCTAssertEqual(state.word, "laconic")
        XCTAssertEqual(state.phonetic, "/ləˈkɑ.nɪk/")
        XCTAssertEqual(state.partOfSpeech, "adj.")
        XCTAssertEqual(state.shortDefinition, "Using very few words; brief and to the point.")
        XCTAssertEqual(state.dateLabel, "DEC 24")
        XCTAssertFalse(state.isLearned)
    }

    func testCultureWordUsesCultureTag() {
        let kayfabe = Word(
            id: "kayfabe",
            word: "kayfabe",
            phonetic: "/ˈkeɪ.feɪb/",
            partOfSpeech: "CULTURE",
            category: .culture,
            definition: "Tacit agreement to treat a staged persona as real.",
            example: "e",
            links: []
        )
        let state = SublexWordAttributes.ContentState.make(
            word: kayfabe,
            isLearned: true,
            date: date,
            calendar: calendar
        )
        XCTAssertEqual(state.partOfSpeech, "CULTURE")
        XCTAssertTrue(state.isLearned)
        XCTAssertEqual(state.shortDefinition, "Tacit agreement to treat a staged persona as real.")
    }

    func testLongDefinitionIsCapped() {
        let long = String(repeating: "word ", count: 40)
        let clipped = SublexWordAttributes.ContentState.shortDefinition(from: long)
        XCTAssertTrue(clipped.hasSuffix("…"))
        XCTAssertLessThanOrEqual(clipped.count, SublexWordAttributes.ContentState.definitionLimit)
    }

    func testDayIDUsesCalendarDate() {
        XCTAssertEqual(SublexWordAttributes.dayID(for: date, calendar: calendar), "2026-12-24")
    }
}

final class LiveActivityPreferenceTests: XCTestCase {
    func testMissingPreferenceDefaultsOn() {
        XCTAssertTrue(LiveActivityLifecycle.isPreferenceEnabled(nil))
        XCTAssertTrue(LiveActivityLifecycle.isPreferenceEnabled(true))
        XCTAssertFalse(LiveActivityLifecycle.isPreferenceEnabled(false))
        XCTAssertNil(AppSettings.default.dynamicIslandEnabled)
    }

    func testTogglePreferencePersists() {
        let suite = "liveactivity.settings.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let store = SettingsStore(defaults: defaults)

        var settings = AppSettings.default
        settings.dynamicIslandEnabled = false
        store.save(settings)
        XCTAssertEqual(store.load().dynamicIslandEnabled, false)

        settings.dynamicIslandEnabled = true
        store.save(settings)
        XCTAssertEqual(store.load().dynamicIslandEnabled, true)
        defaults.removePersistentDomain(forName: suite)
    }

    @MainActor
    func testAppModelTogglePersistsAcrossReload() {
        let progressURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        let suite = "liveactivity.model.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let words = [
            Word(id: "laconic", word: "laconic", phonetic: "/ləˈkɑ.nɪk/", partOfSpeech: "adj.",
                 category: .vocab, definition: "Brief.", example: "e", links: [])
        ]
        let model = AppModel(
            words: words,
            store: ProgressStore(fileURL: progressURL),
            settingsStore: SettingsStore(defaults: defaults)
        )
        XCTAssertTrue(model.isDynamicIslandEnabled)
        model.setDynamicIslandEnabled(false)
        XCTAssertFalse(model.isDynamicIslandEnabled)

        let reopened = AppModel(
            words: words,
            store: ProgressStore(fileURL: progressURL),
            settingsStore: SettingsStore(defaults: defaults)
        )
        XCTAssertFalse(reopened.isDynamicIslandEnabled)
        XCTAssertEqual(reopened.settings.dynamicIslandEnabled, false)
        defaults.removePersistentDomain(forName: suite)
    }
}

@MainActor
final class LiveActivityLifecycleTests: XCTestCase {
    private let word = Word(
        id: "laconic",
        word: "laconic",
        phonetic: "/ləˈkɑ.nɪk/",
        partOfSpeech: "adj.",
        category: .vocab,
        definition: "Using very few words.",
        example: "e",
        links: []
    )

    func testUnlearnedWordPresentsLiveActivity() {
        let transition = LiveActivityLifecycle.transition(
            preferenceEnabled: true,
            activitiesEnabled: true,
            word: word,
            isLearned: false,
            isSkipped: false,
            date: Date()
        )
        guard case .present(let state) = transition else {
            return XCTFail("expected present, got \(transition)")
        }
        XCTAssertEqual(state.word, "laconic")
        XCTAssertFalse(state.isLearned)
    }

    func testLearnDismissesLiveActivity() {
        let transition = LiveActivityLifecycle.transition(
            preferenceEnabled: true,
            activitiesEnabled: true,
            word: word,
            isLearned: true,
            isSkipped: false,
            date: Date()
        )
        XCTAssertEqual(transition, .dismiss)
    }

    func testSkipDismissesLiveActivity() {
        let transition = LiveActivityLifecycle.transition(
            preferenceEnabled: true,
            activitiesEnabled: true,
            word: word,
            isLearned: false,
            isSkipped: true,
            date: Date()
        )
        XCTAssertEqual(transition, .dismiss)
    }

    func testDisabledPreferenceOrAuthorizationDismisses() {
        XCTAssertEqual(
            LiveActivityLifecycle.transition(
                preferenceEnabled: false, activitiesEnabled: true, word: word,
                isLearned: false, isSkipped: false, date: Date()
            ),
            .dismiss
        )
        XCTAssertEqual(
            LiveActivityLifecycle.transition(
                preferenceEnabled: true, activitiesEnabled: false, word: word,
                isLearned: false, isSkipped: false, date: Date()
            ),
            .dismiss
        )
    }

    func testLearnEndsActivityImmediately() {
        let fake = RecordingLiveActivitySync()
        let model = makeModel(liveActivities: fake)
        XCTAssertFalse(model.isLearned)
        XCTAssertEqual(fake.lastSync?.isLearned, false)
        model.learn()
        XCTAssertTrue(model.isLearned)
        XCTAssertGreaterThanOrEqual(fake.endCount, 1)
        XCTAssertEqual(fake.lastSync?.isLearned, true)
        XCTAssertEqual(
            LiveActivityLifecycle.transition(
                preferenceEnabled: fake.lastSync?.preferenceEnabled ?? false,
                activitiesEnabled: true,
                word: fake.lastSync?.word,
                isLearned: fake.lastSync?.isLearned ?? false,
                isSkipped: fake.lastSync?.isSkipped ?? false,
                date: fake.lastSync?.date ?? Date()
            ),
            .dismiss
        )
    }

    func testSkipEndsActivityImmediately() {
        let fake = RecordingLiveActivitySync()
        let other = Word(id: "other", word: "other", phonetic: "a", partOfSpeech: "n.", category: .vocab,
                         definition: "Another.", example: "e", links: [])
        let store = ProgressStore(fileURL: URL.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let model = AppModel(words: [word, other], store: store, liveActivities: fake)
        model.skip()
        XCTAssertEqual(fake.lastSync?.isSkipped, true)
        XCTAssertEqual(fake.endCount, 1)
    }

    func testTurningToggleOffEndsActivity() {
        let fake = RecordingLiveActivitySync()
        let model = makeModel(liveActivities: fake)
        model.setDynamicIslandEnabled(false)
        XCTAssertGreaterThanOrEqual(fake.endCount, 1)
        XCTAssertEqual(fake.lastSync?.preferenceEnabled, false)
    }

    private func makeModel(liveActivities: RecordingLiveActivitySync) -> AppModel {
        AppModel(
            words: [word],
            store: ProgressStore(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")),
            liveActivities: liveActivities
        )
    }
}

@MainActor
private final class RecordingLiveActivitySync: LiveActivitySyncing {
    var areActivitiesEnabled = true
    var lastSync: LiveActivityRequest?
    var endCount = 0

    func sync(_ request: LiveActivityRequest, pin: Bool, onScheduled: @escaping @MainActor (Date?) -> Void) {
        lastSync = request
        let transition = LiveActivityLifecycle.transition(
            preferenceEnabled: request.preferenceEnabled,
            activitiesEnabled: areActivitiesEnabled,
            word: request.word,
            isLearned: request.isLearned,
            isSkipped: request.isSkipped,
            date: request.date
        )
        if transition == .dismiss { endCount += 1 }
    }
}
