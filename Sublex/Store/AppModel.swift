import Foundation
import SwiftUI
import WidgetKit

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var state: QueueState
    @Published private(set) var lists: [WordList]
    @Published private(set) var reviewRecords: [String: ReviewRecord]
    @Published var settings: AppSettings
    private(set) var words: [String: Word] = [:]
    private let catalog: [Word]
    private let store: ProgressStore
    private let listsStore: ListsStore
    private let settingsStore: SettingsStore
    private let widgetStore: WidgetSnapshotStore
    private let reviewStore: ReviewStore
    private var engine: QueueEngine
    private let clock: () -> Date
    private let sync: FeedSync?
    var notifications: NotificationManager?

    init(words: [Word], store: ProgressStore, engine: QueueEngine = QueueEngine(),
         listsStore: ListsStore = ListsStore(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent("unused-lists.json")),
         settingsStore: SettingsStore = SettingsStore(defaults: UserDefaults(suiteName: "app.sublex.isolated.\(UUID().uuidString)") ?? .standard),
         widgetStore: WidgetSnapshotStore = WidgetSnapshotStore(defaults: UserDefaults(suiteName: "app.sublex.widget.\(UUID().uuidString)") ?? .standard),
         reviewStore: ReviewStore = ReviewStore(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent("unused-review-\(UUID().uuidString).json")),
         notifications: NotificationManager? = nil,
         sync: FeedSync? = nil, clock: @escaping () -> Date = Date.init) {
        self.catalog = words
        self.store = store
        self.listsStore = listsStore
        self.settingsStore = settingsStore
        self.widgetStore = widgetStore
        self.reviewStore = reviewStore
        self.notifications = notifications
        self.clock = clock
        self.sync = sync
        for w in words { self.words[w.id] = w }
        var engine = engine
        engine.register(words)
        let loadedSettings = settingsStore.load()
        engine.mix = loadedSettings.wordMix
        engine.dropTime = loadedSettings.dropTimeInterval
        self.engine = engine
        self.settings = loadedSettings
        self.lists = listsStore.load().lists
        self.reviewRecords = reviewStore.load().records
        if var saved = store.load() {
            engine.appendNew(words, to: &saved)
            engine.rollover(&saved, now: clock())
            engine.realignForMix(&saved)
            state = saved
        } else {
            state = engine.seeded(words: words, now: clock())
        }
        persist()
    }

    var today: Word? { state.currentID.flatMap { words[$0] } }
    var isLearned: Bool { state.isCurrentLearned }
    var streak: Int { state.streak }
    var date: Date { clock() }

    func learn() {
        mutate { engine.learn(&$0, now: clock()) }
        notifications?.cancelToday()
    }
    func skip() { mutate { engine.skip(&$0) } }
    func refresh() {
        mutate { engine.rollover(&$0, now: clock()) }
        syncNotifications()
    }

    func syncFeed() async {
        guard let sync else { return }
        let fetched = await sync.fetch(now: clock())
        guard !fetched.isEmpty else { return }
        for w in fetched { words[w.id] = w }
        engine.register(fetched)
        mutate { engine.appendNew(fetched, to: &$0) }
    }

    // MARK: History

    func history(query: String = "", filter: HistoryFilter = .all) -> [HistoryEntry] {
        HistoryBank.entries(
            learned: state.learned,
            words: words,
            query: query,
            filter: filter,
            now: clock()
        )
    }

    // MARK: Review

    func makeReviewSession() -> ReviewSession {
        ReviewSession.start(learned: state.learned, records: reviewRecords)
    }

    func saveReviewRecords(_ records: [String: ReviewRecord]) {
        reviewRecords = records
        reviewStore.save(ReviewState(records: records))
    }

    // MARK: Lists

    func isSaved(_ wordID: String) -> Bool {
        lists.contains { $0.contains(wordID) }
    }

    func listsContaining(_ wordID: String) -> [WordList] {
        lists.filter { $0.contains(wordID) }
    }

    @discardableResult
    func createList(named name: String) -> WordList? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let list = WordList(name: trimmed, createdAt: clock())
        lists.append(list)
        persistLists()
        return list
    }

    func renameList(_ id: UUID, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let index = lists.firstIndex(where: { $0.id == id }) else { return }
        lists[index].name = trimmed
        persistLists()
    }

    func deleteList(_ id: UUID) {
        lists.removeAll { $0.id == id }
        persistLists()
    }

    func addWord(_ wordID: String, to listID: UUID) {
        guard words[wordID] != nil, let index = lists.firstIndex(where: { $0.id == listID }) else { return }
        guard !lists[index].wordIDs.contains(wordID) else { return }
        lists[index].wordIDs.append(wordID)
        persistLists()
    }

    func removeWord(_ wordID: String, from listID: UUID) {
        guard let index = lists.firstIndex(where: { $0.id == listID }) else { return }
        lists[index].wordIDs.removeAll { $0 == wordID }
        persistLists()
    }

    func toggleWord(_ wordID: String, in listID: UUID) {
        if lists.first(where: { $0.id == listID })?.contains(wordID) == true {
            removeWord(wordID, from: listID)
        } else {
            addWord(wordID, to: listID)
        }
    }

    func words(in list: WordList) -> [Word] {
        list.wordIDs.compactMap { words[$0] }
    }

    func exportText(for list: WordList) -> String {
        list.formattedText(words: words)
    }

    func sortedLists(query: String = "", sort: ListSort = .recent) -> [WordList] {
        ListCatalog.filtered(lists, query: query, sort: sort)
    }

    // MARK: Settings

    func updateSettings(_ change: (inout AppSettings) -> Void) {
        var next = settings
        change(&next)
        apply(next)
    }

    func setAppearance(_ mode: AppearanceMode) {
        updateSettings { $0.appearance = mode }
    }

    func setDropTime(_ date: Date) {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
        updateSettings {
            $0.dropHour = comps.hour ?? 7
            $0.dropMinute = comps.minute ?? 0
        }
    }

    func setWordMix(_ mix: WordMix) {
        updateSettings { $0.wordMix = mix }
    }

    func setNudgeIntensity(_ intensity: NudgeIntensity) {
        updateSettings { $0.nudgeIntensity = intensity }
    }

    func setQuietHours(start: Date, end: Date) {
        let startComps = Calendar.current.dateComponents([.hour, .minute], from: start)
        let endComps = Calendar.current.dateComponents([.hour, .minute], from: end)
        updateSettings {
            $0.quietStartHour = startComps.hour ?? 22
            $0.quietStartMinute = startComps.minute ?? 0
            $0.quietEndHour = endComps.hour ?? 7
            $0.quietEndMinute = endComps.minute ?? 0
        }
    }

    func setWidgetDisplay(_ display: WidgetDisplay) {
        updateSettings { $0.widgetDisplay = display }
    }

    // MARK: Developer fixtures

    func seedTwoWeeksOfDemoHistory() {
        let fixture = DemoSeed.twoWeekFixture(words: catalog, now: clock())
        state = fixture.state
        lists = fixture.lists
        reviewRecords = fixture.reviews
        persist()
        persistLists()
        persistReviews()
    }

    func resetLocalData() {
        store.delete()
        listsStore.delete()
        reviewStore.delete()
        lists = []
        reviewRecords = [:]
        state = engine.seeded(words: catalog, now: clock())
        persist()
        persistLists()
        persistReviews()
    }

    private func apply(_ next: AppSettings) {
        let mixChanged = next.wordMix != settings.wordMix
        let dropChanged = next.dropHour != settings.dropHour || next.dropMinute != settings.dropMinute
        settings = next
        settingsStore.save(next)
        engine.mix = next.wordMix
        engine.dropTime = next.dropTimeInterval
        if mixChanged {
            mutate { engine.realignForMix(&$0) }
        } else if dropChanged {
            refresh()
        } else {
            publishWidget()
            syncNotifications()
        }
    }

    private func mutate(_ change: (inout QueueState) -> Void) {
        var next = state
        change(&next)
        state = next
        persist()
    }

    private func persist() {
        store.save(state)
        publishWidget()
        syncNotifications()
    }

    private func persistLists() { listsStore.save(ListsState(lists: lists)) }

    private func persistReviews() { reviewStore.save(ReviewState(records: reviewRecords)) }

    func publishWidget() {
        widgetStore.save(WidgetSnapshot.make(
            word: today,
            isLearned: isLearned,
            display: settings.widgetDisplay,
            now: clock()
        ))
        WidgetCenter.shared.reloadAllTimelines()
    }

    func syncNotifications() {
        notifications?.reschedule(word: today, isLearned: isLearned, settings: settings, now: clock())
    }
}
