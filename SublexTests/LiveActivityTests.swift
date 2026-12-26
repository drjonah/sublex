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
        XCTAssertNil(AppSettings.default.pinningEnabled)
        XCTAssertTrue(AppSettings.default.allowsPinning)
    }

    func testTogglePreferencePersists() {
        let suite = "liveactivity.settings.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let store = SettingsStore(defaults: defaults)

        var settings = AppSettings.default
        settings.pinningEnabled = false
        store.save(settings)
        XCTAssertEqual(store.load().pinningEnabled, false)

        settings.pinningEnabled = true
        store.save(settings)
        XCTAssertEqual(store.load().pinningEnabled, true)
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
        XCTAssertTrue(model.settings.allowsPinning)
        model.updateSettings { $0.allowsPinning = false }
        XCTAssertFalse(model.settings.allowsPinning)

        let reopened = AppModel(
            words: words,
            store: ProgressStore(fileURL: progressURL),
            settingsStore: SettingsStore(defaults: defaults)
        )
        XCTAssertFalse(reopened.settings.allowsPinning)
        XCTAssertEqual(reopened.settings.pinningEnabled, false)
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

    private func request(allowed: Bool = true, change: PinChange = .none, isLearned: Bool = false) -> LiveActivityRequest {
        LiveActivityRequest(pinningAllowed: allowed, change: change, word: word, isLearned: isLearned,
                            date: Date(), nextDrop: Date())
    }

    func testAPinnedWordShowsBeforeAndAfterItIsLearned() throws {
        let state = try XCTUnwrap(request().content(activitiesEnabled: true))
        XCTAssertEqual(state.word, "laconic")
        XCTAssertFalse(state.isLearned)
        let learned = try XCTUnwrap(request(isLearned: true).content(activitiesEnabled: true))
        XCTAssertTrue(learned.isLearned)
    }

    func testNothingShowsWhenUnpinnedOrNotAllowed() {
        XCTAssertNil(request(change: .unpin).content(activitiesEnabled: true))
        XCTAssertNil(request(allowed: false, change: .pin).content(activitiesEnabled: true))
        XCTAssertNil(request(change: .pin).content(activitiesEnabled: false))
    }

    func testAWordIsPinnedOnlyByTappingThePin() {
        let fake = FakeLiveActivities()
        let model = makeModel(liveActivities: fake)
        model.refresh()
        model.learn()
        XCTAssertFalse(model.isPinned)
        model.togglePin()
        XCTAssertTrue(model.isPinned)
    }

    func testAPinnedWordStaysAfterItIsLearned() {
        let fake = FakeLiveActivities()
        let model = makeModel(liveActivities: fake)
        model.togglePin()
        model.learn()
        XCTAssertTrue(model.isLearned)
        XCTAssertEqual(fake.lastSync?.isLearned, true)
        XCTAssertTrue(model.isPinned)
    }

    func testUnpinningKeepsPinningAllowed() {
        let model = makeModel(liveActivities: FakeLiveActivities())
        model.togglePin()
        model.togglePin()
        XCTAssertFalse(model.isPinned)
        XCTAssertTrue(model.settings.allowsPinning)
        model.refresh()
        XCTAssertFalse(model.isPinned)
        model.togglePin()
        XCTAssertTrue(model.isPinned)
    }

    func testASwipedAwayWordStaysAwayUntilPinnedAgain() {
        let fake = FakeLiveActivities()
        let model = makeModel(liveActivities: fake)
        model.togglePin()
        fake.shownDay = nil
        XCTAssertFalse(model.isPinned)
        model.refresh()
        XCTAssertFalse(model.isPinned)
        model.togglePin()
        XCTAssertTrue(model.isPinned)
    }

    func testANewWordStartsUnpinned() {
        var now = Date()
        let model = makeModel(liveActivities: FakeLiveActivities(), clock: { now })
        model.togglePin()
        XCTAssertTrue(model.isPinned)
        now = model.nextDrop
        model.refresh()
        XCTAssertFalse(model.isPinned)
    }

    func testTurningPinningOffRemovesTheWordAndOnDoesNotRestoreIt() {
        let model = makeModel(liveActivities: FakeLiveActivities())
        model.togglePin()
        model.updateSettings { $0.allowsPinning = false }
        XCTAssertFalse(model.isPinned)
        model.togglePin()
        XCTAssertFalse(model.isPinned)
        model.updateSettings { $0.allowsPinning = true }
        XCTAssertFalse(model.isPinned)
    }

    func testThePromptTurnsPinningOnAndPins() {
        let model = makeModel(liveActivities: FakeLiveActivities())
        model.updateSettings { $0.allowsPinning = false }
        model.allowPinningAndPin()
        XCTAssertTrue(model.settings.allowsPinning)
        XCTAssertTrue(model.isPinned)
    }

    func testBlockedLiveActivitiesAreNeverPinned() {
        let fake = FakeLiveActivities()
        let model = makeModel(liveActivities: fake)
        model.togglePin()
        fake.areActivitiesEnabled = false
        XCTAssertFalse(model.areLiveActivitiesEnabled)
        XCTAssertFalse(model.isPinned)
    }

    private func makeModel(liveActivities: FakeLiveActivities, clock: @escaping () -> Date = Date.init) -> AppModel {
        AppModel(
            words: [word],
            store: ProgressStore.temporary(),
            liveActivities: liveActivities,
            clock: clock
        )
    }
}

/// Follows the same rules as `LiveActivityManager`, without a Lock Screen.
@MainActor
final class FakeLiveActivities: LiveActivitySyncing {
    var areActivitiesEnabled = true
    private(set) var lastSync: LiveActivityRequest?
    private var shownDaysChanged: (@MainActor (Set<String>) -> Void)?
    var shownDay: String? {
        didSet { shownDaysChanged?(Set([shownDay].compactMap { $0 })) }
    }

    func sync(_ request: LiveActivityRequest) {
        lastSync = request
        let day = Calendar.current.civilDateString(for: request.date)
        let mayShow = request.content(activitiesEnabled: areActivitiesEnabled) != nil
        shownDay = mayShow && (request.change == .pin || shownDay == day) ? day : nil
    }

    func observeShownDays(_ onChange: @escaping @MainActor (Set<String>) -> Void) {
        shownDaysChanged = onChange
    }
}
