import Foundation

/// Pure queue logic. All time is injected so it is deterministic under test.
struct QueueEngine {
    /// A recycled word re-enters the unseen queue this many positions from the front,
    /// so it never reappears the next day.
    static let recycleSpacing = 3

    var calendar: Calendar = .current
    /// Seconds after midnight at which a new word drops.
    var dropTime: TimeInterval = 7 * 3600
    /// Filters which unseen words may become today's word. Default `.both` keeps M1 behavior.
    var mix: WordMix = .both
    /// Category lookup used by `mix`. Empty catalog means every id is eligible.
    var catalog: [String: WordCategory] = [:]

    mutating func register(_ words: [Word]) {
        for word in words { catalog[word.id] = word.category }
    }

    func matches(_ id: String) -> Bool {
        guard mix != .both else { return true }
        guard let category = catalog[id] else { return mix != .culture }
        return mix.allows(category)
    }

    func dropDay(for date: Date) -> Date {
        calendar.startOfDay(for: date.addingTimeInterval(-dropTime))
    }

    private func dayDiff(_ a: Date, _ b: Date) -> Int {
        calendar.dateComponents([.day], from: a, to: b).day ?? 0
    }

    func seeded(words: [Word], now: Date) -> QueueState {
        var state = QueueState(unseen: words.map(\.id))
        state.currentDropDay = dropDay(for: now)
        advance(&state)
        return state
    }

    func appendNew(_ words: [Word], to state: inout QueueState) {
        var known = Set(state.unseen).union(state.learned.keys).union(state.skipped)
        if let id = state.currentID { known.insert(id) }
        for w in words where known.insert(w.id).inserted { state.unseen.append(w.id) }
        if state.currentID == nil { advance(&state) }
    }

    func rollover(_ state: inout QueueState, now: Date) {
        let today = dropDay(for: now)
        guard let current = state.currentDropDay else {
            state.currentDropDay = today
            if state.currentID == nil { advance(&state) }
            return
        }
        guard today > current else { return }

        if let id = state.currentID, state.learned[id] == nil, !state.skipped.contains(id) {
            let index = min(Self.recycleSpacing, state.unseen.count)
            state.unseen.insert(id, at: index)
        }
        if let last = state.lastLearnedDropDay, dayDiff(last, today) > 1 {
            state.streak = 0
        } else if state.lastLearnedDropDay == nil {
            state.streak = 0
        }
        state.currentDropDay = today
        state.currentID = nil
        advance(&state)
    }

    /// If today's unlearned word no longer matches the mix, return it to the queue and pick another.
    func realignForMix(_ state: inout QueueState) {
        if let id = state.currentID {
            if state.learned[id] != nil { return }
            if matches(id) { return }
            state.unseen.insert(id, at: 0)
            state.currentID = nil
        }
        advance(&state)
    }

    func learn(_ state: inout QueueState, now: Date) {
        guard let id = state.currentID, state.learned[id] == nil else { return }
        let today = dropDay(for: now)
        state.learned[id] = now
        if let last = state.lastLearnedDropDay, dayDiff(last, today) == 1 {
            state.streak += 1
        } else if state.lastLearnedDropDay != today {
            state.streak = 1
        }
        state.lastLearnedDropDay = today
    }

    func skip(_ state: inout QueueState) {
        guard let id = state.currentID, state.learned[id] == nil else { return }
        state.skipped.append(id)
        state.currentID = nil
        advance(&state)
    }

    private func advance(_ state: inout QueueState) {
        guard let index = state.unseen.firstIndex(where: { matches($0) }) else {
            state.currentID = nil
            return
        }
        state.currentID = state.unseen.remove(at: index)
    }
}
