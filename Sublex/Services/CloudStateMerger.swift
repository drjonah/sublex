import Foundation

/// Deterministic, commutative merge of two device snapshots.
struct CloudStateMerger {
    var calendar: Calendar
    var dropTime: TimeInterval

    init(calendar: Calendar = .current, dropTime: TimeInterval = 7 * 3600) {
        self.calendar = calendar
        self.dropTime = dropTime
    }

    func merge(_ lhs: CloudUserState, _ rhs: CloudUserState, now: Date) -> CloudUserState {
        let learned = lhs.learned.merging(rhs.learned, uniquingKeysWith: min)
        let missed = lhs.missed.merging(rhs.missed, uniquingKeysWith: max).filter { learned[$0.key] == nil }
        let skipped = Array(Set(lhs.skipped).union(rhs.skipped).subtracting(learned.keys)).sorted()

        let tombstones = mergeTombstones(lhs.tombstones, rhs.tombstones)
        let lists = mergeLists(lhs.lists, rhs.lists, tombstones: tombstones)

        var merged = CloudUserState(
            learned: learned,
            missed: missed,
            skipped: skipped,
            currentStreak: 0,
            bestStreak: max(lhs.bestStreak, rhs.bestStreak),
            lastLearnedDropDay: nil,
            learnedDays: creditedDays(lhs).union(creditedDays(rhs)),
            lists: lists,
            tombstones: tombstones
        )
        recomputeStreaks(&merged, now: now)
        return merged.normalized()
    }

    private var engine: QueueEngine { QueueEngine(calendar: calendar, dropTime: dropTime) }

    func dropDay(for date: Date) -> Date { engine.dropDay(for: date) }

    private func creditedDays(_ state: CloudUserState) -> Set<String> {
        state.learnedDays ?? Set(state.learned.values.map { engine.calendarDateString(for: dropDay(for: $0)) })
    }

    private func recomputeStreaks(_ state: inout CloudUserState, now: Date) {
        let streaks = engine.streaks(for: creditedDays(state), through: dropDay(for: now))
        state.bestStreak = max(state.bestStreak, streaks.best)
        state.lastLearnedDropDay = streaks.lastDay
        state.currentStreak = streaks.current
    }

    private func mergeTombstones(_ lhs: [CloudListTombstone], _ rhs: [CloudListTombstone]) -> [CloudListTombstone] {
        var latest: [UUID: Date] = [:]
        for tombstone in lhs + rhs {
            if let existing = latest[tombstone.listID] {
                latest[tombstone.listID] = max(existing, tombstone.deletedAt)
            } else {
                latest[tombstone.listID] = tombstone.deletedAt
            }
        }
        return latest.map { CloudListTombstone(listID: $0.key, deletedAt: $0.value) }
            .sorted { $0.listID.uuidString < $1.listID.uuidString }
    }

    private func mergeLists(_ lhs: [WordList], _ rhs: [WordList], tombstones: [CloudListTombstone]) -> [WordList] {
        var byID: [UUID: WordList] = [:]
        for list in lhs { byID[list.id] = list }
        for list in rhs {
            if let existing = byID[list.id] {
                byID[list.id] = mergeList(existing, list)
            } else {
                byID[list.id] = list
            }
        }
        let deletedAt = Dictionary(uniqueKeysWithValues: tombstones.map { ($0.listID, $0.deletedAt) })
        return byID.values.compactMap { list in
            if let deleted = deletedAt[list.id], deleted >= list.updatedAt { return nil }
            return list
        }
        .sorted { $0.id.uuidString < $1.id.uuidString }
    }

    // Names and membership are independent. Editing one word must not
    // override a concurrent rename or resurrect a different removed word.
    private func mergeList(_ lhs: WordList, _ rhs: WordList) -> WordList {
        let leftNameDate = lhs.renamedAt
        let rightNameDate = rhs.renamedAt
        let nameSource = (leftNameDate, lhs.name) > (rightNameDate, rhs.name) ? lhs : rhs
        let leftFirst = lhs.updatedAt == rhs.updatedAt
            ? rhs.wordIDs.lexicographicallyPrecedes(lhs.wordIDs)
            : lhs.updatedAt > rhs.updatedAt
        var result = nameSource
        result.createdAt = min(lhs.createdAt, rhs.createdAt)
        result.updatedAt = max(lhs.updatedAt, rhs.updatedAt)
        result.renamedAt = max(leftNameDate, rightNameDate)
        result.membershipChanges = lhs.membershipChanges.merging(rhs.membershipChanges, uniquingKeysWith: max)

        let ordered = leftFirst ? lhs.wordIDs + rhs.wordIDs : rhs.wordIDs + lhs.wordIDs
        let left = Set(lhs.wordIDs)
        let right = Set(rhs.wordIDs)
        var seen = Set<String>()
        result.wordIDs = ordered.filter { id in
            guard seen.insert(id).inserted else { return false }
            let a = lhs.membershipChanges[id] ?? (left.contains(id) ? lhs.createdAt : .distantPast)
            let b = rhs.membershipChanges[id] ?? (right.contains(id) ? rhs.createdAt : .distantPast)
            if a == b { return left.contains(id) && right.contains(id) }
            return a > b ? left.contains(id) : right.contains(id)
        }
        return result
    }
}
