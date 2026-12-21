import Foundation
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var state: QueueState
    private(set) var words: [String: Word] = [:]
    private let store: ProgressStore
    private let engine: QueueEngine
    private let clock: () -> Date
    private let sync: FeedSync?

    init(words: [Word], store: ProgressStore, engine: QueueEngine = QueueEngine(),
         sync: FeedSync? = nil, clock: @escaping () -> Date = Date.init) {
        self.store = store
        self.engine = engine
        self.clock = clock
        self.sync = sync
        for w in words { self.words[w.id] = w }
        if var saved = store.load() {
            engine.appendNew(words, to: &saved)
            engine.rollover(&saved, now: clock())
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

    func learn() { mutate { engine.learn(&$0, now: clock()) } }
    func skip() { mutate { engine.skip(&$0) } }
    func refresh() { mutate { engine.rollover(&$0, now: clock()) } }

    func syncFeed() async {
        guard let sync else { return }
        let fetched = await sync.fetch(now: clock())
        guard !fetched.isEmpty else { return }
        for w in fetched { words[w.id] = w }
        mutate { engine.appendNew(fetched, to: &$0) }
    }

    private func mutate(_ change: (inout QueueState) -> Void) {
        var next = state
        change(&next)
        state = next
        persist()
    }

    private func persist() { store.save(state) }
}
