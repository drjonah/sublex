import Foundation

extension Calendar {
    /// Feed dates and credits use the Gregorian civil date in this time zone,
    /// even on a device with a non-Gregorian calendar.
    var civil: Calendar {
        var result = Calendar(identifier: .gregorian)
        result.timeZone = timeZone
        return result
    }

    /// `YYYY-MM-DD` for a date. Independent of clock time.
    func civilDateString(for date: Date) -> String {
        let parts = civil.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}

struct StreakSummary {
    var current: Int
    var best: Int
    var lastDay: Date?
}

/// Pure queue logic. All time is injected so it is deterministic under test.
struct QueueEngine {
    var calendar: Calendar = .current
    /// Seconds after midnight at which a new word drops.
    var dropTime: TimeInterval = 7 * 3600
    // The first release shipped 365 entries. Appending new, dated entries
    // must never shift the rotation on devices with an older catalog.
    private static let rotationSize = 365
    var order: [String] = []
    var pins: [String: String] = [:]

    mutating func register(_ words: [Word]) {
        order = words.map(\.id)
        pins = [:]
        for word in words {
            if let date = word.date { pins[date] = word.id }
        }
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

    /// Local midnight for a `YYYY-MM-DD` date in the current time zone.
    private func dropDay(on value: String) -> Date? {
        let parts = value.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.civil.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
            .map(calendar.startOfDay(for:))
    }

    /// Streaks from credited dates, ignoring dates that have not dropped here yet.
    func streaks(for days: Set<String>, through today: Date) -> StreakSummary {
        var last: Date?
        var run = 0
        var best = 0
        for day in days.compactMap(dropDay(on:)).sorted() where day <= today {
            run = last.map { dayDiff($0, day) == 1 ? run + 1 : 1 } ?? 1
            best = max(best, run)
            last = day
        }
        let current = last.map { dayDiff($0, today) <= 1 ? run : 0 } ?? 0
        return StreakSummary(current: current, best: best, lastDay: last)
    }

    func sharedWordID(on day: Date) -> String? {
        if let pinned = pins[calendar.civilDateString(for: day)] { return pinned }
        let count = min(order.count, Self.rotationSize)
        guard count > 0 else { return nil }
        let civil = calendar.civil
        let epoch = civil.date(from: DateComponents(year: 1970, month: 1, day: 1))!
        let days = civil.dateComponents([.day], from: epoch, to: civil.startOfDay(for: day)).day ?? 0
        return order[(days % count + count) % count]
    }

    static func isCalendarDate(_ value: String) -> Bool {
        let parts = value.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
              (1...12).contains(month) else { return false }
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        guard let date = utc.date(from: DateComponents(year: year, month: month, day: day)) else { return false }
        let check = utc.dateComponents([.year, .month, .day], from: date)
        return check.year == year && check.month == month && check.day == day
    }

    private func dayDiff(_ a: Date, _ b: Date) -> Int {
        calendar.dateComponents([.day], from: a, to: b).day ?? 0
    }

    private func assignShared(_ state: inout QueueState, on day: Date) {
        state.currentID = sharedWordID(on: day)
        state.currentDropDate = calendar.civilDateString(for: day)
    }

    mutating func appendNew(_ words: [Word], to state: inout QueueState) {
        register(words)
        reconcile(&state)
    }

    func reconcile(_ state: inout QueueState) {
        if let day = state.currentDropDay { assignShared(&state, on: day) }
    }

    /// Drop dates on which these words were first learned.
    func creditedDays(for learned: [String: Date]) -> Set<String> {
        Set(learned.values.map { calendar.civilDateString(for: dropDay(for: $0)) })
    }

    private func restoreBestIfNeeded(_ state: inout QueueState) {
        guard state.bestStreak == nil else { return }
        state.bestStreak = max(state.streak, streaks(for: creditedDays(for: state.learned), through: .distantFuture).best)
    }

    private func restoreLearnedDaysIfNeeded(_ state: inout QueueState) {
        guard state.learnedDays == nil else { return }
        var days = creditedDays(for: state.learned)
        if let last = state.lastLearnedDropDay {
            for offset in 0..<max(1, state.streak) {
                if let day = calendar.date(byAdding: .day, value: -offset, to: last) {
                    days.insert(calendar.civilDateString(for: day))
                }
            }
        }
        state.learnedDays = days
    }

    /// Travel moves local midnight. Keep the assigned date and its credit, and
    /// step back only when that date has not dropped in the new time zone.
    private func adoptTimeZone(_ state: inout QueueState, today: Date) {
        guard let current = state.currentDropDay else { return }
        // Older files have no date. The nearest local midnight is the best estimate.
        let assigned = state.currentDropDate.flatMap(dropDay(on:))
            ?? calendar.startOfDay(for: current.addingTimeInterval(12 * 3600))
        guard assigned != current else { return }
        let day = min(assigned, today)
        let summary = streaks(for: state.learnedDays ?? [], through: day)
        state.streak = summary.current
        state.bestStreak = max(state.bestStreak ?? 0, summary.best)
        state.lastLearnedDropDay = summary.lastDay
        state.currentDropDay = day
        assignShared(&state, on: day)
    }

    func rollover(_ state: inout QueueState, now: Date) {
        restoreBestIfNeeded(&state)
        restoreLearnedDaysIfNeeded(&state)
        let today = dropDay(for: now)
        adoptTimeZone(&state, today: today)
        guard let current = state.currentDropDay else {
            state.currentDropDay = today
            if state.currentID == nil { assignShared(&state, on: today) }
            return
        }
        let elapsed = dayDiff(calendar.startOfDay(for: current), today)
        guard elapsed > 0 else { return }
        // A different device may have earned credit before this device's drop.
        // Replay those credits at each boundary, including widget projections.
        var day = calendar.startOfDay(for: current)
        for offset in 0..<elapsed {
            if state.lastLearnedDropDay != day {
                state.streak = 0
                let id = offset == 0 ? state.currentID : sharedWordID(on: day)
                if let id, state.learned[id] == nil {
                    if state.missed == nil { state.missed = [:] }
                    state.missed?[id] = drop(on: day)
                }
            }
            day = calendar.date(byAdding: .day, value: 1, to: day) ?? today
            if state.learnedDays?.contains(calendar.civilDateString(for: day)) == true {
                credit(day, in: &state)
            }
        }
        state.currentDropDay = today
        assignShared(&state, on: today)
    }

    func learn(_ state: inout QueueState, now: Date) {
        guard let id = state.currentID, !state.isCurrentLearned else { return }
        // Moving the drop later can put the clock before today's new cutoff.
        // Credit the day that actually supplied this word.
        let today = state.currentDropDay ?? dropDay(for: now)
        restoreBestIfNeeded(&state)
        state.missed?.removeValue(forKey: id)
        if state.learned[id] == nil { state.learned[id] = now }
        credit(today, in: &state)
        if state.learnedDays == nil { state.learnedDays = [] }
        state.learnedDays?.insert(calendar.civilDateString(for: today))
    }

    private func credit(_ day: Date, in state: inout QueueState) {
        if let last = state.lastLearnedDropDay, dayDiff(last, day) == 1 {
            state.streak += 1
        } else if state.lastLearnedDropDay != day {
            state.streak = 1
        }
        state.bestStreak = max(state.bestStreak ?? 0, state.streak)
        state.lastLearnedDropDay = day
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
