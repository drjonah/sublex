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
        let clipped = long.firstSentence(limit: SublexWordAttributes.ContentState.definitionLimit)
        XCTAssertTrue(clipped.hasSuffix("…"))
        XCTAssertLessThanOrEqual(clipped.count, SublexWordAttributes.ContentState.definitionLimit)
    }

    func testDayIDUsesCalendarDate() {
        XCTAssertEqual(calendar.civilDateString(for: date), "2026-12-24")
    }
}

final class LiveActivityPreferenceTests: XCTestCase {
    func testMissingPreferenceDefaultsOn() {
        XCTAssertNil(AppSettings.default.dynamicIslandEnabled)
        XCTAssertTrue(AppSettings.default.showsDynamicIsland)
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
        XCTAssertTrue(model.settings.showsDynamicIsland)
        model.updateSettings { $0.showsDynamicIsland = false }
        XCTAssertFalse(model.settings.showsDynamicIsland)

        let reopened = AppModel(
            words: words,
            store: ProgressStore(fileURL: progressURL),
            settingsStore: SettingsStore(defaults: defaults)
        )
        XCTAssertFalse(reopened.settings.showsDynamicIsland)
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

    private func request(preferenceEnabled: Bool = true, isLearned: Bool = false) -> LiveActivityRequest {
        LiveActivityRequest(preferenceEnabled: preferenceEnabled, word: word, isLearned: isLearned,
                            date: Date(), nextDrop: Date(), upcomingWord: nil, followingDrop: Date())
    }

    func testOnlyAnUnlearnedWordIsShown() throws {
        let state = try XCTUnwrap(request().content(activitiesEnabled: true))
        XCTAssertEqual(state.word, "laconic")
        XCTAssertFalse(state.isLearned)
        XCTAssertNil(request(isLearned: true).content(activitiesEnabled: true))
    }

    func testDisabledPreferenceOrAuthorizationDismisses() {
        XCTAssertNil(request(preferenceEnabled: false).content(activitiesEnabled: true))
        XCTAssertNil(request().content(activitiesEnabled: false))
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
    }

    func testTurningToggleOffEndsActivity() {
        let fake = RecordingLiveActivitySync()
        let model = makeModel(liveActivities: fake)
        model.updateSettings { $0.showsDynamicIsland = false }
        XCTAssertGreaterThanOrEqual(fake.endCount, 1)
        XCTAssertEqual(fake.lastSync?.preferenceEnabled, false)
    }

    func testPinFollowsTheLockScreen() {
        let fake = RecordingLiveActivitySync()
        let model = makeModel(liveActivities: fake)
        XCTAssertFalse(model.isPinned)
        fake.show()
        XCTAssertTrue(model.isPinned)
        fake.shownDaysChanged?(["2001-01-01"])
        XCTAssertFalse(model.isPinned)
    }

    func testOneTapRestoresADismissedWord() {
        let fake = RecordingLiveActivitySync()
        let model = makeModel(liveActivities: fake)
        fake.show()
        fake.shownDaysChanged?([])
        XCTAssertFalse(model.isPinned)
        model.refresh()
        XCTAssertFalse(fake.lastPin)
        model.togglePin()
        XCTAssertTrue(fake.lastPin)
        XCTAssertTrue(model.settings.showsDynamicIsland)
    }

    func testUnpinningLastsUntilPinnedAgain() {
        let fake = RecordingLiveActivitySync()
        let model = makeModel(liveActivities: fake)
        fake.show()
        model.togglePin()
        XCTAssertFalse(model.isPinned)
        model.refresh()
        XCTAssertEqual(fake.lastSync?.preferenceEnabled, false)
        XCTAssertFalse(fake.lastPin)
        model.togglePin()
        XCTAssertEqual(fake.lastSync?.preferenceEnabled, true)
        XCTAssertTrue(fake.lastPin)
    }

    func testALearnedWordCanBePinnedAgain() throws {
        let fake = RecordingLiveActivitySync()
        let model = makeModel(liveActivities: fake)
        fake.show()
        model.learn()
        XCTAssertNil(fake.lastSync?.content(activitiesEnabled: true))
        fake.shownDaysChanged?([])
        XCTAssertFalse(model.isPinned)

        model.togglePin()
        XCTAssertTrue(fake.lastPin)
        let shown = try XCTUnwrap(fake.lastSync?.content(activitiesEnabled: true))
        XCTAssertTrue(shown.isLearned)
        fake.show()
        XCTAssertTrue(model.isPinned)
        model.refresh()
        XCTAssertNotNil(fake.lastSync?.content(activitiesEnabled: true))

        model.togglePin()
        XCTAssertFalse(model.isPinned)
        XCTAssertNil(fake.lastSync?.content(activitiesEnabled: true))
    }

    func testBlockedLiveActivitiesAreNeverPinned() {
        let fake = RecordingLiveActivitySync()
        let model = makeModel(liveActivities: fake)
        fake.show()
        fake.areActivitiesEnabled = false
        XCTAssertFalse(model.areLiveActivitiesEnabled)
        XCTAssertFalse(model.isPinned)
    }

    private func makeModel(liveActivities: RecordingLiveActivitySync) -> AppModel {
        AppModel(
            words: [word],
            store: ProgressStore.temporary(),
            liveActivities: liveActivities
        )
    }
}

@MainActor
final class RecordingLiveActivitySync: LiveActivitySyncing {
    var areActivitiesEnabled = true
    var lastSync: LiveActivityRequest?
    var lastPin = false
    var endCount = 0
    var shownDaysChanged: (@MainActor (Set<String>) -> Void)?

    func sync(_ request: LiveActivityRequest, pin: Bool, onScheduled: @escaping @MainActor (Date?) -> Void) {
        lastSync = request
        lastPin = pin
        if request.content(activitiesEnabled: areActivitiesEnabled) == nil { endCount += 1 }
    }

    func observeShownDays(_ onChange: @escaping @MainActor (Set<String>) -> Void) {
        shownDaysChanged = onChange
    }

    /// Puts the last requested word on the Lock Screen.
    func show() {
        guard let date = lastSync?.date else { return }
        shownDaysChanged?([Calendar.current.civilDateString(for: date)])
    }
}
