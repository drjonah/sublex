import Foundation

/// Pure queue logic. All time is injected so it is deterministic under test.
struct QueueEngine {
    var calendar: Calendar = .current
    /// Seconds after midnight at which a new word drops.
    var dropTime: TimeInterval = 7 * 3600
    /// Filters which unseen words may become today's word.
    var mix: WordMix = .both
    /// Category lookup used by `mix`. Empty catalog means every id is eligible.
    var catalog: [String: WordCategory] = [:]

    mutating func register(_ words: [Word]) {
        for word in words { catalog[word.id] = word.category }
    }

    func matches(_ id: String) -> Bool {
        guard let category = catalog[id] else { return catalog.isEmpty }
        return mix.allows(category)
    }

    func dropDay(for date: Date) -> Date {
        let start = calendar.startOfDay(for: date)
        if date >= drop(on: start) { return start }
        return calendar.date(byAdding: .day, value: -1, to: start) ?? start
    }

    func drop(on day: Date) -> Date {
        NudgeScheduler.dropDate(on: day, hour: Int(dropTime) / 3600,
                                minute: Int(dropTime) / 60 % 60, calendar: calendar)
    }

    func nextDrop(after now: Date) -> Date {
        NudgeScheduler.nextDropDate(after: now, hour: Int(dropTime) / 3600,
                                    minute: Int(dropTime) / 60 % 60, calendar: calendar)
    }

    // Preserve editorial order within each category and spread the minority
    // category throughout the queue. The result itself is persisted.
    private func balanced(_ ids: [String]) -> [String] {
        let culture = ids.filter { catalog[$0] == .culture }
        guard !culture.isEmpty, culture.count < ids.count else { return ids }
        let vocab = ids.filter { catalog[$0] != .culture }
        var used = 0
        return ids.indices.map { index in
            let target = ((index + 1) * culture.count + (ids.count - 1) / 2) / ids.count
            if target > used {
                defer { used += 1 }
                return culture[used]
            }
            return vocab[index - used]
        }
    }

    private func dayDiff(_ a: Date, _ b: Date) -> Int {
        calendar.dateComponents([.day], from: a, to: b).day ?? 0
    }

    func seeded(words: [Word], now: Date) -> QueueState {
        var state = QueueState(unseen: balanced(words.map(\.id)))
        state.bestStreak = 0
        state.currentDropDay = dropDay(for: now)
        advance(&state)
        return state
    }

    func appendNew(_ words: [Word], to state: inout QueueState) {
        var known = Set(state.unseen).union(state.learned.keys).union(state.skipped)
        if let id = state.currentID { known.insert(id) }
        let additions = words.filter { known.insert($0.id).inserted }
        if !additions.isEmpty {
            state.unseen = balanced(state.unseen + additions.map(\.id))
        }
        if state.currentID == nil { advance(&state) }
    }

    private func restoreBestIfNeeded(_ state: inout QueueState) {
        guard state.bestStreak == nil else { return }
        var best = state.streak
        var run = 0
        var previous: Date?
        for day in Set(state.learned.values.map(dropDay(for:))).sorted() {
            if let previous, dayDiff(previous, day) == 1 { run += 1 }
            else { run = 1 }
            best = max(best, run)
            previous = day
        }
        state.bestStreak = best
    }

    func rollover(_ state: inout QueueState, now: Date) {
        restoreBestIfNeeded(&state)
        let today = dropDay(for: now)
        guard let current = state.currentDropDay else {
            state.currentDropDay = today
            if state.currentID == nil { advance(&state) }
            return
        }
        let elapsed = dayDiff(calendar.startOfDay(for: current), today)
        guard elapsed > 0 else { return }
        if !state.isCurrentLearned || elapsed > 1 { state.streak = 0 }
        state.currentDropDay = today
        // Project each missed day just as the widget does. Moving a miss to the
        // back avoids cycling through the same few words during a long absence.
        for offset in 0..<elapsed {
            if let id = state.currentID, state.learned[id] == nil {
                let day = calendar.date(byAdding: .day, value: offset, to: current) ?? current
                if state.missed == nil { state.missed = [:] }
                state.missed?[id] = drop(on: day)
                state.unseen.append(id)
            }
            advance(&state)
            if state.currentID == nil { break }
        }
    }

    /// A change of mix only affects future draws. Keep a valid daily word
    /// through relaunch, even when it is outside the new mix.
    func fillVacancy(_ state: inout QueueState) {
        if let id = state.currentID {
            guard !catalog.isEmpty, catalog[id] == nil else { return }
            if state.learned[id] == nil { state.unseen.insert(id, at: 0) }
        }
        advance(&state)
    }

    func learn(_ state: inout QueueState, now: Date) {
        guard let id = state.currentID, state.learned[id] == nil else { return }
        // Moving the drop later can put the clock before today's new cutoff.
        // Credit the day that actually supplied this word.
        let today = state.currentDropDay ?? dropDay(for: now)
        restoreBestIfNeeded(&state)
        state.missed?.removeValue(forKey: id)
        state.learned[id] = now
        if let last = state.lastLearnedDropDay, dayDiff(last, today) == 1 {
            state.streak += 1
        } else if state.lastLearnedDropDay != today {
            state.streak = 1
        }
        state.bestStreak = max(state.bestStreak ?? 0, state.streak)
        state.lastLearnedDropDay = today
    }

    private func advance(_ state: inout QueueState) {
        guard let index = state.unseen.firstIndex(where: { matches($0) }) else {
            state.currentID = nil
            return
        }
        state.currentID = state.unseen.remove(at: index)
    }
}

extension QueueEngine {
    /// Project the queue without mutating progress. Each entry starts at the
    /// scheduled local time, so relaunching within a day gives the same timeline.
    func timeline(state: QueueState, words: [String: Word], display: WidgetDisplay,
                  now: Date, days: Int = 30) -> [WidgetSnapshot] {
        var projected = state
        var date = drop(on: dropDay(for: now))
        var entries = [WidgetSnapshot]()
        for _ in 0..<days {
            let word = projected.currentID.flatMap { words[$0] }
            entries.append(.make(word: word, isLearned: projected.isCurrentLearned, display: display, now: date))
            guard word != nil else { return entries }
            date = nextDrop(after: date)
            rollover(&projected, now: date)
        }
        entries.append(.make(word: nil, isLearned: true, display: display, now: date))
        return entries
    }
}
