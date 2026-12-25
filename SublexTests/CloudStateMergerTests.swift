import XCTest
@testable import Sublex

final class CloudStateMergerTests: XCTestCase {
    var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    var merger: CloudStateMerger {
        CloudStateMerger(calendar: calendar, dropTime: 7 * 3600)
    }

    func date(_ day: Int, _ hour: Int = 9) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    func testUnionKeepsLearnedWordsFromBothDevicesAndEarliestTimestamp() {
        let local = CloudUserState(learned: ["laconic": date(20, 9), "eschew": date(21, 10)])
        let remote = CloudUserState(learned: ["laconic": date(20, 8), "kayfabe": date(22, 11)])
        let merged = merger.merge(local, remote, now: date(22, 12))
        XCTAssertEqual(Set(merged.learned.keys), ["laconic", "eschew", "kayfabe"])
        XCTAssertEqual(merged.learned["laconic"], date(20, 8))
        XCTAssertEqual(merged.learned["eschew"], date(21, 10))
        XCTAssertEqual(merged.learned["kayfabe"], date(22, 11))
    }

    func testMissedUnionUsesLatestDateAndDropsLearnedWords() {
        let local = CloudUserState(
            learned: ["laconic": date(21)],
            missed: ["eschew": date(20), "kayfabe": date(19)]
        )
        let remote = CloudUserState(
            learned: ["kayfabe": date(22)],
            missed: ["eschew": date(21), "sonder": date(20)]
        )
        let merged = merger.merge(local, remote, now: date(22))
        XCTAssertEqual(merged.missed["eschew"], date(21))
        XCTAssertEqual(merged.missed["sonder"], date(20))
        XCTAssertNil(merged.missed["laconic"])
        XCTAssertNil(merged.missed["kayfabe"])
    }

    func testSkippedIDsUnionAndDropLearnedWords() {
        let local = CloudUserState(learned: ["laconic": date(20)], skipped: ["eschew", "kayfabe"])
        let remote = CloudUserState(skipped: ["kayfabe", "sonder", "laconic"])
        let merged = merger.merge(local, remote, now: date(20))
        XCTAssertEqual(merged.skipped, ["eschew", "kayfabe", "sonder"])
    }

    func testStreakRecomputesAcrossDevicesAndKeepsBest() {
        let local = CloudUserState(
            learned: ["w0": date(20), "w1": date(21)],
            currentStreak: 2,
            bestStreak: 2
        )
        let remote = CloudUserState(
            learned: ["w2": date(22)],
            currentStreak: 1,
            bestStreak: 9
        )
        let merged = merger.merge(local, remote, now: date(22, 12))
        XCTAssertEqual(merged.currentStreak, 3)
        XCTAssertEqual(merged.bestStreak, 9)
        XCTAssertEqual(merged.lastLearnedDropDay, merger.dropDay(for: date(22)))
    }

    func testMissedDayResetsCurrentStreakWithoutWipingBest() {
        let local = CloudUserState(learned: ["w0": date(20), "w1": date(21)], currentStreak: 2, bestStreak: 2)
        let remote = CloudUserState(learned: ["w0": date(20)], currentStreak: 0, bestStreak: 4)
        let merged = merger.merge(local, remote, now: date(23, 12))
        XCTAssertEqual(merged.currentStreak, 0)
        XCTAssertEqual(merged.bestStreak, 4)
    }

    func testListRenameUsesLastWriteWinsAndUnionsWords() {
        let id = UUID(uuidString: "AAAAAAAA-AAAA-AAAA-AAAA-AAAAAAAAAAAA")!
        let local = CloudUserState(lists: [
            WordList(id: id, name: "Inbox", wordIDs: ["laconic"], createdAt: date(1), updatedAt: date(10))
        ])
        let remote = CloudUserState(lists: [
            WordList(id: id, name: "Favorites", wordIDs: ["kayfabe"], createdAt: date(1), updatedAt: date(12))
        ])
        let merged = merger.merge(local, remote, now: date(12))
        XCTAssertEqual(merged.lists.count, 1)
        XCTAssertEqual(merged.lists[0].name, "Favorites")
        XCTAssertEqual(merged.lists[0].wordIDs, ["kayfabe", "laconic"])
        XCTAssertEqual(merged.lists[0].updatedAt, date(12))
    }

    func testDeletedListStaysDeletedWhenTombstoneIsNewer() {
        let id = UUID(uuidString: "BBBBBBBB-BBBB-BBBB-BBBB-BBBBBBBBBBBB")!
        let local = CloudUserState(
            lists: [WordList(id: id, name: "Old", wordIDs: ["laconic"], createdAt: date(1), updatedAt: date(8))],
            tombstones: []
        )
        let remote = CloudUserState(
            lists: [],
            tombstones: [CloudListTombstone(listID: id, deletedAt: date(9))]
        )
        let merged = merger.merge(local, remote, now: date(10))
        XCTAssertTrue(merged.lists.isEmpty)
        XCTAssertEqual(merged.tombstones, [CloudListTombstone(listID: id, deletedAt: date(9))])
    }

    func testListEditedAfterTombstoneSurvives() {
        let id = UUID(uuidString: "CCCCCCCC-CCCC-CCCC-CCCC-CCCCCCCCCCCC")!
        let local = CloudUserState(
            lists: [WordList(id: id, name: "Restored", wordIDs: ["laconic"], createdAt: date(1), updatedAt: date(11))],
            tombstones: [CloudListTombstone(listID: id, deletedAt: date(9))]
        )
        let merged = merger.merge(local, CloudUserState(), now: date(12))
        XCTAssertEqual(merged.lists.map(\.name), ["Restored"])
    }

    func testMergeIsCommutativeAndIdempotent() {
        let id = UUID(uuidString: "DDDDDDDD-DDDD-DDDD-DDDD-DDDDDDDDDDDD")!
        let a = CloudUserState(
            learned: ["laconic": date(20, 9)],
            missed: ["eschew": date(19)],
            skipped: ["old"],
            currentStreak: 1,
            bestStreak: 3,
            lists: [WordList(id: id, name: "A", wordIDs: ["laconic"], createdAt: date(1), updatedAt: date(4))],
            tombstones: []
        )
        let b = CloudUserState(
            learned: ["kayfabe": date(21, 10)],
            missed: ["sonder": date(20)],
            skipped: ["legacy"],
            currentStreak: 1,
            bestStreak: 2,
            lists: [WordList(id: id, name: "B", wordIDs: ["kayfabe"], createdAt: date(1), updatedAt: date(5))],
            tombstones: [CloudListTombstone(listID: UUID(uuidString: "EEEEEEEE-EEEE-EEEE-EEEE-EEEEEEEEEEEE")!, deletedAt: date(3))]
        )
        let now = date(21, 12)
        let ab = merger.merge(a, b, now: now)
        let ba = merger.merge(b, a, now: now)
        XCTAssertEqual(ab, ba)
        XCTAssertEqual(merger.merge(ab, b, now: now), ab)
        XCTAssertEqual(merger.merge(ab, ab, now: now), ab)
    }

    func testMembershipRemovalSurvivesOtherEditsAndAllowsReadding() {
        let original = WordList(name: "Saved", wordIDs: ["a"], createdAt: date(1))
        var removed = original
        removed.wordIDs = []
        removed.membershipChanges["a"] = date(2)
        removed.updatedAt = date(2)
        var edited = original
        edited.wordIDs.append("b")
        edited.membershipChanges["b"] = date(3)
        edited.updatedAt = date(3)
        let merged = merger.merge(CloudUserState(lists: [removed]), CloudUserState(lists: [edited]), now: date(4))
        XCTAssertEqual(merged.lists.first?.wordIDs, ["b"])
        edited.membershipChanges["a"] = date(5)
        let restored = merger.merge(merged, CloudUserState(lists: [edited]), now: date(5))
        XCTAssertTrue(restored.lists.first?.contains("a") == true)
    }

    func testRepeatedWordCreditsSurviveSyncAndTimeChanges() {
        let local = CloudUserState(learned: ["w": date(19)], learnedDays: ["2026-12-19", "2026-12-20"])
        let remote = CloudUserState(learned: ["w": date(21)], learnedDays: ["2026-12-21"])
        let result = merger.merge(local, remote, now: date(21))
        XCTAssertEqual(result.currentStreak, 3)
        XCTAssertEqual(result.learned["w"], date(19))
    }

    func testLegacyWordListDecodesWithoutUpdatedAt() throws {
        let json = """
        {"id":"FFFFFFFF-FFFF-FFFF-FFFF-FFFFFFFFFFFF","name":"Inbox","wordIDs":["laconic"],"createdAt":0}
        """
        let list = try JSONDecoder().decode(WordList.self, from: Data(json.utf8))
        XCTAssertEqual(list.name, "Inbox")
        XCTAssertEqual(list.updatedAt, list.createdAt)
    }
}

@MainActor
final class CloudSyncEngineTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    func date(_ day: Int, hour: Int = 9, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    func testNoAccountLeavesLocalStateUnchanged() async {
        let local = CloudUserState(learned: ["laconic": date(20)], currentStreak: 1, bestStreak: 1)
        let client = MemoryCloudDatabaseClient(availability: .noAccount, remote: CloudUserState(learned: ["kayfabe": date(21)]))
        let engine = CloudSyncEngine(client: client)
        let result = await engine.sync(local: local, now: date(21))
        XCTAssertEqual(result.status, .unavailable)
        XCTAssertFalse(result.didChangeLocal)
        XCTAssertEqual(result.state.learned, local.learned)
        XCTAssertTrue(client.saved.isEmpty)
        XCTAssertEqual(Set((client.remote?.learned ?? [:]).keys), ["kayfabe"])
    }

    func testRestrictedAndUnavailableAreLocalNoOps() async {
        for availability in [CloudAccountAvailability.restricted, .couldNotDetermine, .unavailable] {
            let local = CloudUserState(learned: ["laconic": date(20)])
            let client = MemoryCloudDatabaseClient(availability: availability, remote: CloudUserState(learned: ["kayfabe": date(21)]))
            let engine = CloudSyncEngine(client: client)
            let result = await engine.sync(local: local, now: date(21))
            XCTAssertEqual(result.status, .unavailable, "\(availability)")
            XCTAssertEqual(result.state.learned, local.learned)
            XCTAssertTrue(client.saved.isEmpty)
        }
    }

    func testFetchFailureLeavesLocalStateUnchanged() async {
        let local = CloudUserState(learned: ["laconic": date(20)])
        let client = MemoryCloudDatabaseClient(availability: .available, remote: CloudUserState(learned: ["kayfabe": date(21)]))
        client.fetchError = URLError(.notConnectedToInternet)
        let engine = CloudSyncEngine(client: client)
        let result = await engine.sync(local: local, now: date(21))
        XCTAssertEqual(result.status, .unavailable)
        XCTAssertFalse(result.didChangeLocal)
        XCTAssertEqual(result.state.learned, local.learned)
        XCTAssertTrue(client.saved.isEmpty)
    }

    func testSuccessfulSyncMergesRemoteLearnedWordAndUploads() async {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let local = CloudUserState(learned: ["laconic": date(20)], currentStreak: 1, bestStreak: 1)
        let remote = CloudUserState(learned: ["kayfabe": date(20)], currentStreak: 1, bestStreak: 1)
        let client = MemoryCloudDatabaseClient(availability: .available, remote: remote)
        let engine = CloudSyncEngine(client: client, calendar: calendar, dropTime: 7 * 3600)
        let result = await engine.sync(local: local, now: date(20))
        XCTAssertEqual(result.status, .on)
        XCTAssertTrue(result.didChangeLocal)
        XCTAssertEqual(Set(result.state.learned.keys), ["laconic", "kayfabe"])
        XCTAssertEqual(client.saved.count, 1)
        XCTAssertEqual(Set((client.remote?.learned ?? [:]).keys), ["laconic", "kayfabe"])
    }

    func testConflictRefetchesBeforeRetry() async {
        let client = MemoryCloudDatabaseClient()
        client.conflict = CloudUserState(learned: ["remote": date(20)])
        let engine = CloudSyncEngine(client: client)
        let local = CloudUserState(learned: ["local": date(21)])
        let result = await engine.sync(local: local, now: date(21))
        XCTAssertEqual(result.status, .on)
        XCTAssertEqual(Set(result.state.learned.keys), ["local", "remote"])
        XCTAssertEqual(client.saved, [result.state])
    }

    func testRepeatedSyncIsIdempotent() async {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let local = CloudUserState(learned: ["laconic": date(20)], currentStreak: 1, bestStreak: 1)
        let client = MemoryCloudDatabaseClient(availability: .available, remote: local)
        let engine = CloudSyncEngine(client: client, calendar: calendar, dropTime: 7 * 3600)
        let first = await engine.sync(local: local, now: date(20))
        let second = await engine.sync(local: first.state, now: date(20))
        XCTAssertEqual(first.state, second.state)
        XCTAssertFalse(second.didChangeLocal)
    }

    @MainActor
    func testAppModelAppliesRemoteHistoryWithoutCloudKit() async {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let engine = QueueEngine(calendar: calendar, dropTime: 7 * 3600)
        let words = [
            Word(id: "w0", word: "w0", phonetic: "", partOfSpeech: "adj.", category: .vocab,
                 definition: "d", example: "e", links: []),
            Word(id: "w1", word: "w1", phonetic: "", partOfSpeech: "adj.", category: .vocab,
                 definition: "d", example: "e", links: [])
        ]
        let store = ProgressStore(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let remote = CloudUserState(learned: ["w0": date(20)], currentStreak: 1, bestStreak: 1)
        let client = MemoryCloudDatabaseClient(availability: .available, remote: remote)
        let cloud = CloudSyncEngine(client: client, calendar: calendar, dropTime: 7 * 3600)
        let model = AppModel(words: words, store: store, engine: engine, cloudSync: cloud, clock: { self.date(20) })
        model.learn()
        await model.syncCloudNow()
        XCTAssertEqual(model.cloudSyncStatus, .on)
        XCTAssertNotNil(model.state.learned["w0"])
        XCTAssertNotNil(model.state.learned["w1"])
        XCTAssertEqual(model.streak, 1)
    }

    func testSharedCreditAtLaterLocalDrop() async {
        var now = date(24, hour: 6, minute: 59)
        let drop = date(24, hour: 7)
        let remote = CloudUserState(learned: ["ubiquitous": date(24, hour: 6)], learnedDays: ["2026-12-24"])
        let client = MemoryCloudDatabaseClient(remote: remote)
        let widget = WidgetSnapshotStore(defaults: UserDefaults(suiteName: UUID().uuidString)!)
        let activity = RecordingLiveActivitySync()
        let store = ProgressStore(fileURL: URL.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let model = AppModel(words: WordFeed.bundled(in: Bundle(for: AppModel.self)), store: store,
                             engine: QueueEngine(calendar: calendar), widgetStore: widget, liveActivities: activity,
                             cloudSync: CloudSyncEngine(client: client), clock: { now })
        model.updateSettings { $0.remindersEnabled = true }
        XCTAssertEqual(activity.lastSync?.upcomingWord?.id, "ubiquitous")

        await model.syncCloudNow()
        XCTAssertFalse(model.isLearned)
        XCTAssertEqual(model.streak, 0)
        XCTAssertNil(activity.lastSync?.upcomingWord)
        let timeline = widget.timeline()
        XCTAssertEqual(timeline.first { $0.updatedAt == drop }?.isLearned, true)
        let alerts = NudgeScheduler.reminders(for: timeline, settings: model.settings, now: now, calendar: calendar)
        XCTAssertFalse(alerts.contains { $0.date == drop })
        XCTAssertTrue(alerts.contains { $0.date == date(25, hour: 7) })

        now = drop
        model.refresh()
        XCTAssertEqual(model.today?.id, "ubiquitous")
        XCTAssertTrue(model.isLearned)
        XCTAssertEqual(model.streak, 1)
        XCTAssertEqual(widget.load()?.isLearned, true)
        XCTAssertEqual(activity.lastSync?.isLearned, true)
        XCTAssertEqual(activity.lastSync?.upcomingWord?.id, "equanimity")

        await model.syncCloudNow()
        XCTAssertTrue(model.isLearned)
        XCTAssertEqual(model.streak, 1)
    }

    func testTimeZoneChangeKeepsTodaysCreditAfterSync() async {
        var west = Calendar(identifier: .gregorian)
        west.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        var east = west
        east.timeZone = TimeZone(identifier: "America/New_York")!
        var now = west.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 9))!
        let words = WordFeed.bundled(in: Bundle(for: AppModel.self))
        let store = ProgressStore(fileURL: URL.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let cloud = CloudSyncEngine(client: MemoryCloudDatabaseClient())
        let home = AppModel(words: words, store: store, engine: QueueEngine(calendar: west), cloudSync: cloud, clock: { now })
        home.learn()
        now = west.date(byAdding: .day, value: 1, to: now)!
        home.refresh()
        home.learn()
        await home.syncCloudNow()
        XCTAssertEqual(home.streak, 2)

        // Land in New York on the same date.
        now = east.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 21))!
        let away = AppModel(words: words, store: store, engine: QueueEngine(calendar: east), cloudSync: cloud, clock: { now })
        await away.syncCloudNow()
        XCTAssertEqual(away.cloudSyncStatus, .on)
        XCTAssertTrue(away.isLearned)
        away.learn()
        XCTAssertEqual(away.streak, 2)
    }

    func testConcurrentEditAndFailedSave() async {
        let client = MemoryCloudDatabaseClient()
        let store = ProgressStore(fileURL: URL.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let model = AppModel(words: WordFeed.bundled(in: Bundle(for: AppModel.self)), store: store,
                             cloudSync: CloudSyncEngine(client: client))
        client.onFetch = { _ = model.createList(named: "While syncing") }
        model.learn()
        await model.syncCloudNow()
        XCTAssertEqual(model.lists.map(\.name), ["While syncing"])
        XCTAssertEqual(client.remote?.lists.map(\.name), ["While syncing"])

        client.saveError = URLError(.notConnectedToInternet)
        _ = model.createList(named: "Offline")
        await model.syncCloudNow()
        XCTAssertEqual(model.cloudSyncStatus, .unavailable)
        XCTAssertEqual(model.lists.count, 2)
        client.saveError = nil
        await model.syncCloudNow()
        XCTAssertEqual(client.remote?.lists.count, 2)
        XCTAssertTrue(model.isLearned)
    }

    @MainActor
    func testAppModelWithoutEngineStaysLocal() async {
        let words = [
            Word(id: "w0", word: "w0", phonetic: "", partOfSpeech: "adj.", category: .vocab,
                 definition: "d", example: "e", links: [])
        ]
        let store = ProgressStore(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let model = AppModel(words: words, store: store, clock: { self.date(20) })
        model.learn()
        await model.syncCloudNow()
        XCTAssertEqual(model.cloudSyncStatus, .unavailable)
        XCTAssertTrue(model.isLearned)
    }
}

/// In-memory stand-in used by unit tests. Never talks to CloudKit.
@MainActor
private final class MemoryCloudDatabaseClient: CloudDatabaseClient {
    var availability: CloudAccountAvailability
    var remote: CloudUserState?
    var fetchError: Error?
    var saveError: Error?
    var onFetch: (() -> Void)?
    var conflict: CloudUserState?
    private(set) var saved: [CloudUserState] = []

    init(availability: CloudAccountAvailability = .available, remote: CloudUserState? = nil) {
        self.availability = availability
        self.remote = remote
    }

    func accountAvailability() async -> CloudAccountAvailability { availability }

    func fetchState() async throws -> CloudUserState? {
        if let fetchError { throw fetchError }
        onFetch?()
        onFetch = nil
        return remote
    }

    func saveState(_ state: CloudUserState) async throws {
        if let saveError { throw saveError }
        if let conflict {
            remote = conflict
            self.conflict = nil
            throw CloudSyncError.conflict
        }
        remote = state
        saved.append(state)
    }
}
