import Foundation
import SwiftUI
import WidgetKit

@MainActor
@Observable
final class AppModel {
    private(set) var state: QueueState
    private(set) var lists: [WordList]
    private(set) var reviewRecords: [String: ReviewRecord]
    private(set) var settings: AppSettings
    private(set) var words: [String: Word] = [:]
    private var catalog: [Word]
    private let store: ProgressStore
    private let listsStore: ListsStore
    private let settingsStore: SettingsStore
    private let widgetStore: WidgetSnapshotStore
    private let reviewStore: ReviewStore
    private var engine: QueueEngine
    private let clock: () -> Date
    private let sync: FeedSync?
    private let cloudSync: CloudSyncEngine?
    private let notifications: NotificationManager?
    private var scheduledActivityDrop: Date?
    private let liveActivities: LiveActivitySyncing?
    private var shownActivityDays = Set<String>()
    private let gameCenter: GameCenterReporting?
    private(set) var loadFailed = false
    private(set) var isGameCenterAuthenticated = false
    var saveFailed = false
    private(set) var cloudSyncStatus: CloudSyncStatus = .unavailable
    private var cloudTombstones: [CloudListTombstone] = []
    private var cloudSyncTask: Task<Void, Never>?
    private var applyingCloudState = false
    private var syncRequested = false
    private var savedIDs = Set<String>()
    private var historyBank = HistoryBank(learned: [:], words: [:])
    private var timeline = [WidgetSnapshot]()
    private(set) var nextDrop: Date
    private(set) var date: Date

    init(words: [Word], store: ProgressStore, engine: QueueEngine = QueueEngine(),
         listsStore: ListsStore = .temporary(),
         settingsStore: SettingsStore = SettingsStore(defaults: AppModel.isolatedDefaults()),
         widgetStore: WidgetSnapshotStore = WidgetSnapshotStore(defaults: AppModel.isolatedDefaults()),
         reviewStore: ReviewStore = .temporary(),
         notifications: NotificationManager? = nil,
         liveActivities: LiveActivitySyncing? = nil,
         sync: FeedSync? = nil, cloudSync: CloudSyncEngine? = nil,
         gameCenter: GameCenterReporting? = nil, clock: @escaping () -> Date = Date.init) {
        let now = clock()
        let catalog = WordFeed.merging(words, with: sync?.cached() ?? [])
        self.catalog = catalog
        self.store = store
        self.listsStore = listsStore
        self.settingsStore = settingsStore
        self.widgetStore = widgetStore
        self.reviewStore = reviewStore
        self.notifications = notifications
        self.liveActivities = liveActivities
        self.gameCenter = gameCenter
        self.clock = clock
        self.sync = sync
        self.cloudSync = cloudSync
        self.words = Dictionary(uniqueKeysWithValues: catalog.map { ($0.id, $0) })
        var engine = engine
        let settings = settingsStore.load()
        engine.dropTime = settings.dropTimeInterval
        self.engine = engine
        self.settings = settings
        date = now
        nextDrop = engine.nextDrop(after: now)
        lists = []
        reviewRecords = [:]
        state = QueueState()
        do {
            guard !catalog.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
            let storedLists = try listsStore.read()
            lists = storedLists?.lists ?? []
            cloudTombstones = storedLists?.tombstones ?? []
            reviewRecords = try reviewStore.read()?.records ?? [:]
            let previous = try store.read()
            var current = previous ?? QueueState()
            self.engine.register(catalog)
            self.engine.rollover(&current, now: now)
            self.engine.reconcile(&current)
            state = current
            savedIDs = Set(lists.flatMap(\.wordIDs))
            rebuildHistory()
            if current != previous { store.save(current, onFailure: reportFailure) }
            updateTimeline()
        } catch {
            // Never replace an unreadable file with an empty history.
            loadFailed = true
        }
        liveActivities?.observeShownDays { [weak self] in self?.shownActivityDays = $0 }
    }

    /// Keeps tests and screenshots away from the user's preferences.
    nonisolated static func isolatedDefaults() -> UserDefaults {
        UserDefaults(suiteName: "app.sublex.isolated.\(UUID().uuidString)") ?? .standard
    }

    var today: Word? { state.currentID.flatMap { words[$0] } }
    var isLearned: Bool { state.isCurrentLearned }
    var streak: Int { state.streak }
    var bestStreak: Int { max(state.bestStreak ?? 0, streak) }
    var canReview: Bool { state.learned.keys.contains { words[$0] != nil } }

    func learn() {
        guard clock() < nextDrop else { refresh(); return }
        if mutate({ engine.learn(&$0, now: clock()) }) {
            reportAchievements()
        }
    }

    func refresh(calendarChanged: Bool = false) {
        guard !loadFailed else { return }
        date = clock()
        if calendarChanged {
            engine.calendar = .current
            rebuildHistory()
        }
        nextDrop = engine.nextDrop(after: date)
        if !mutate({ engine.rollover(&$0, now: date) }) {
            if calendarChanged {
                updateTimeline()
            } else {
                syncNotifications()
            }
        }
    }

    func syncFeed() async {
        guard !loadFailed, let sync else { return }
        let remote = await sync.fetch(now: clock())
        guard !remote.isEmpty else { return }
        let merged = WordFeed.merging(catalog, with: remote)
        guard merged != catalog else { return }
        catalog = merged
        words = Dictionary(uniqueKeysWithValues: catalog.map { ($0.id, $0) })
        rebuildHistory()
        if !mutate({ engine.appendNew(catalog, to: &$0) }) { updateTimeline() }
    }

    private func rebuildHistory() {
        historyBank = HistoryBank(learned: state.learned, missed: state.missed ?? [:], words: words, calendar: engine.calendar)
    }

    func history(query: String = "", filter: HistoryFilter = .all) -> [HistoryEntry] {
        historyBank.results(query: query, filter: filter, now: date)
    }

    // MARK: Review

    func makeReviewSession() -> ReviewSession {
        ReviewSession.start(learned: state.learned.filter { words[$0.key] != nil }, records: reviewRecords)
    }

    func saveReviewRecords(_ records: [String: ReviewRecord]) {
        reviewRecords = records
        persistReviews()
    }

    func completeReviewSession(_ session: ReviewSession) {
        guard session.isPerfectFiveCardSession else { return }
        mutate { $0.perfectReviewCount = ($0.perfectReviewCount ?? 0) + 1 }
        reportAchievements()
    }

    // MARK: Lists

    func isSaved(_ wordID: String) -> Bool {
        savedIDs.contains(wordID)
    }

    @discardableResult
    func createList(named name: String) -> WordList? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let now = clock()
        let list = WordList(name: trimmed, createdAt: now, updatedAt: now)
        lists.append(list)
        persistLists()
        return list
    }

    func renameList(_ id: UUID, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let index = lists.firstIndex(where: { $0.id == id }) else { return }
        lists[index].name = trimmed
        let now = clock()
        lists[index].updatedAt = now
        lists[index].renamedAt = now
        persistLists()
    }

    func deleteList(_ id: UUID) {
        lists.removeAll { $0.id == id }
        cloudTombstones.removeAll { $0.listID == id }
        cloudTombstones.append(CloudListTombstone(listID: id, deletedAt: clock()))
        persistLists()
    }

    func addWord(_ wordID: String, to listID: UUID) {
        guard words[wordID] != nil else { return }
        setWord(wordID, in: listID, saved: true)
    }

    func removeWord(_ wordID: String, from listID: UUID) {
        setWord(wordID, in: listID, saved: false)
    }

    private func setWord(_ wordID: String, in listID: UUID, saved: Bool) {
        guard let index = lists.firstIndex(where: { $0.id == listID }),
              lists[index].contains(wordID) != saved else { return }
        if saved {
            lists[index].wordIDs.append(wordID)
        } else {
            lists[index].wordIDs.removeAll { $0 == wordID }
        }
        let now = clock()
        lists[index].updatedAt = now
        lists[index].membershipChanges[wordID] = now
        persistLists()
    }

    func words(in list: WordList, query: String = "") -> [Word] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return list.wordIDs.compactMap { id in
            guard let word = words[id] else { return nil }
            return needle.isEmpty || word.word.localizedStandardContains(needle)
                || word.definition.localizedStandardContains(needle) ? word : nil
        }
    }

    // MARK: Settings

    var pronunciationStyle: PronunciationStyle {
        get { settings.pronunciationStyle ?? .simple }
        set { updateSettings { $0.pronunciationStyle = newValue } }
    }

    func updateSettings(_ change: (inout AppSettings) -> Void) {
        var next = settings
        change(&next)
        apply(next)
    }

    /// A control's two-way connection to one preference.
    func binding<Value>(_ setting: WritableKeyPath<AppSettings, Value>) -> Binding<Value> {
        Binding { self.settings[keyPath: setting] } set: { value in
            self.updateSettings { $0[keyPath: setting] = value }
        }
    }

    var areLiveActivitiesEnabled: Bool {
        liveActivities?.areActivitiesEnabled ?? false
    }

    /// Whether today's word is on the Lock Screen right now.
    var isPinned: Bool {
        guard settings.showsDynamicIsland, areLiveActivitiesEnabled, let dropDayID else { return false }
        return shownActivityDays.contains(dropDayID)
    }

    private var dropDayID: String? {
        state.currentDropDay.map { engine.calendar.civilDateString(for: $0) }
    }

    func togglePin() {
        let pin = !isPinned
        let learnedDay = pin && isLearned ? dropDayID : nil
        updateSettings {
            $0.showsDynamicIsland = pin
            $0.learnedPinDay = learnedDay
        }
        // Only an explicit pin brings back a word that was learned, swiped away or timed out.
        if pin { syncLiveActivity(pin: true) }
    }

    #if DEBUG
    // MARK: Developer fixtures

    func seedTwoWeeksOfDemoHistory() {
        let fixture = DemoSeed.twoWeekFixture(words: catalog, now: clock())
        state = fixture.state
        lists = fixture.lists
        rebuildHistory()
        persist()
        persistLists()
    }

    #endif

    private func apply(_ next: AppSettings) {
        let old = settings
        guard !loadFailed, old != next else { return }
        settings = next
        settingsStore.save(next)
        engine.dropTime = next.dropTimeInterval
        let timingChanged = old.dropTimeInterval != next.dropTimeInterval
        if timingChanged {
            date = clock()
            nextDrop = engine.nextDrop(after: date)
            if mutate({ engine.rollover(&$0, now: date) }) { return }
        }
        if timingChanged || old.widgetDisplay != next.widgetDisplay {
            updateTimeline()
        } else if old.nudgeIntensity != next.nudgeIntensity || old.remindersEnabled != next.remindersEnabled ||
                    old.quietHours != next.quietHours {
            syncNotifications()
        }
        if old.dynamicIslandEnabled != next.dynamicIslandEnabled {
            syncLiveActivity(pin: next.showsDynamicIsland)
        }
    }

    @discardableResult
    private func mutate(_ change: (inout QueueState) -> Void) -> Bool {
        guard !loadFailed else { return false }
        var next = state
        change(&next)
        guard next != state else { return false }
        let historyChanged = next.learned != state.learned || next.missed != state.missed
        state = next
        if historyChanged { rebuildHistory() }
        persist()
        scheduleCloudSync()
        return true
    }

    private var reportFailure: @MainActor () -> Void {
        { [weak self] in self?.saveFailed = true }
    }

    private func persist() {
        guard !loadFailed else { return }
        store.save(state, onFailure: reportFailure)
        updateTimeline()
    }

    private func persistLists() {
        guard !loadFailed else { return }
        savedIDs = Set(lists.flatMap(\.wordIDs))
        listsStore.save(ListsState(lists: lists, tombstones: cloudTombstones), onFailure: reportFailure)
        scheduleCloudSync()
    }

    private func persistReviews() {
        guard !loadFailed else { return }
        reviewStore.save(ReviewState(records: reviewRecords), onFailure: reportFailure)
    }

    func retrySaving() {
        persist()
        persistLists()
        persistReviews()
    }

    private func updateTimeline() {
        timeline = engine.timeline(state: state, words: words, display: settings.widgetDisplay, now: clock())
        if widgetStore.save(timeline), notifications != nil {
            WidgetCenter.shared.reloadAllTimelines()
        }
        syncNotifications()
    }

    func syncNotifications() {
        rescheduleReminders()
        syncLiveActivity()
    }

    private func rescheduleReminders() {
        notifications?.reschedule(timeline: timeline, settings: settings, now: clock(), excluding: scheduledActivityDrop)
    }

    private func syncLiveActivity(pin: Bool = false) {
        guard !loadFailed, let liveActivities, let day = state.currentDropDay else { return }
        // A scheduled activity always alerts. Never bypass the user's reminder preferences.
        let canAlert = settings.remindersEnabled == true &&
            state.learnedDays?.contains(engine.calendar.civilDateString(for: nextDrop)) != true &&
            !NudgeScheduler.isInQuietHours(nextDrop, quietHours: settings.quietHours, calendar: engine.calendar) &&
            !engine.calendar.isDate(day, inSameDayAs: nextDrop)
        let upcoming = canAlert ? engine.sharedWordID(on: nextDrop).flatMap { words[$0] } : nil
        let request = LiveActivityRequest(
            preferenceEnabled: settings.showsDynamicIsland,
            word: today,
            isLearned: isLearned,
            keepsLearned: settings.learnedPinDay == dropDayID,
            date: day,
            nextDrop: nextDrop,
            upcomingWord: upcoming,
            followingDrop: engine.nextDrop(after: nextDrop)
        )
        liveActivities.sync(request, pin: pin) { [weak self] scheduled in
            guard let self, self.scheduledActivityDrop != scheduled else { return }
            self.scheduledActivityDrop = scheduled
            self.rescheduleReminders()
        }
    }
}

// MARK: - iCloud

extension AppModel {
    private func cloudUserState() -> CloudUserState {
        CloudUserState(
            learned: state.learned,
            missed: state.missed ?? [:],
            skipped: state.skipped,
            currentStreak: state.streak,
            bestStreak: bestStreak,
            lastLearnedDropDay: state.lastLearnedDropDay,
            learnedDays: state.learnedDays,
            lists: lists,
            tombstones: cloudTombstones
        ).normalized()
    }

    func syncCloudNow() async {
        guard !loadFailed, let cloudSync else { return }
        guard cloudSyncStatus != .syncing else {
            syncRequested = true
            return
        }
        cloudSyncTask?.cancel()
        cloudSyncTask = nil
        cloudSyncStatus = .syncing
        repeat {
            syncRequested = false
            let local = cloudUserState()
            let merger = CloudStateMerger(calendar: engine.calendar, dropTime: engine.dropTime)
            // Moving today's time later must not undo credit already earned.
            let effectiveNow = max(clock(), state.currentDropDay.map(engine.drop(on:)) ?? .distantPast)
            let result = await cloudSync.sync(local: local, now: effectiveNow, merger: merger)
            // A user may have edited a list or learned a word while suspended.
            // Never apply a response over an updated local snapshot.
            if local != cloudUserState() || engine.dropTime != merger.dropTime || engine.calendar != merger.calendar {
                syncRequested = true
            }
            if Task.isCancelled {
                cloudSyncStatus = .unavailable
                scheduleCloudSync()
                return
            }
            if !syncRequested {
                if result.didChangeLocal { applyCloudUserState(result.state) }
                cloudSyncStatus = result.status
            }
        } while syncRequested
    }

    private func scheduleCloudSync() {
        guard cloudSync != nil, !loadFailed, !applyingCloudState else { return }
        cloudSyncTask?.cancel()
        cloudSyncTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(1.5)) } catch { return }
            self?.cloudSyncTask = nil
            await self?.syncCloudNow()
        }
    }

    private func applyCloudUserState(_ cloud: CloudUserState) {
        applyingCloudState = true
        defer { applyingCloudState = false }
        var next = state
        next.learned = cloud.learned
        next.learnedDays = cloud.learnedDays
        next.missed = cloud.missed
        next.skipped = cloud.skipped
        next.streak = cloud.currentStreak
        next.bestStreak = cloud.bestStreak
        next.lastLearnedDropDay = cloud.lastLearnedDropDay
        if next != state {
            state = next
            rebuildHistory()
            persist()
        }
        let mergedLists = cloud.lists.sorted { $0.createdAt < $1.createdAt }
        if mergedLists != lists || cloud.tombstones != cloudTombstones {
            lists = mergedLists
            cloudTombstones = cloud.tombstones
            persistLists()
        }
        reportAchievements()
    }
}

// MARK: - Game Center

extension AppModel {
    func authenticateGameCenter() {
        guard let gameCenter else { return }
        gameCenter.authenticate { [weak self] in
            guard let self else { return }
            self.isGameCenterAuthenticated = gameCenter.isAuthenticated
            if self.isGameCenterAuthenticated {
                self.reportAchievements()
            }
        }
    }

    /// Shows Apple's sign-in screen. `false` when iOS has not offered one.
    func signInToGameCenter() -> Bool {
        gameCenter?.presentSignIn() ?? false
    }

    func reportAchievements() {
        guard let gameCenter, gameCenter.isAuthenticated else { return }
        isGameCenterAuthenticated = true
        gameCenter.report(
            AchievementEvaluator.allProgress(
                bestStreak: bestStreak,
                learnedCount: state.learned.count,
                perfectReviewSessions: state.perfectReviewCount ?? 0
            )
        )
    }
}
