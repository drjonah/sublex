import Foundation

/// Deterministic, commutative merge of two device snapshots.
struct CloudStateMerger {
    var calendar: Calendar
    var dropTime: TimeInterval

    func merge(_ lhs: CloudUserState, _ rhs: CloudUserState, now: Date) -> CloudUserState {
        let learned = lhs.learned.merging(rhs.learned, uniquingKeysWith: min)
        let missed = lhs.missed.merging(rhs.missed, uniquingKeysWith: max).filter { learned[$0.key] == nil }
        let skipped = Array(Set(lhs.skipped).union(rhs.skipped).subtracting(learned.keys))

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

    private func creditedDays(_ state: CloudUserState) -> Set<String> {
        state.learnedDays ?? engine.creditedDays(for: state.learned)
    }

    private func recomputeStreaks(_ state: inout CloudUserState, now: Date) {
        let streaks = engine.streaks(for: creditedDays(state), through: engine.dropDay(for: now))
        state.bestStreak = max(state.bestStreak, streaks.best)
        state.lastLearnedDropDay = streaks.lastDay
        state.currentStreak = streaks.current
    }

    private func mergeTombstones(_ lhs: [CloudListTombstone], _ rhs: [CloudListTombstone]) -> [CloudListTombstone] {
        Dictionary((lhs + rhs).map { ($0.listID, $0.deletedAt) }, uniquingKeysWith: max)
            .map { CloudListTombstone(listID: $0.key, deletedAt: $0.value) }
    }

    private func mergeLists(_ lhs: [WordList], _ rhs: [WordList], tombstones: [CloudListTombstone]) -> [WordList] {
        let deletedAt = Dictionary(uniqueKeysWithValues: tombstones.map { ($0.listID, $0.deletedAt) })
        return Dictionary((lhs + rhs).map { ($0.id, $0) }, uniquingKeysWith: mergeList)
            .values.filter { $0.updatedAt > deletedAt[$0.id] ?? .distantPast }
    }

    // Names and membership are independent. Editing one word must not
    // override a concurrent rename or resurrect a different removed word.
    private func mergeList(_ lhs: WordList, _ rhs: WordList) -> WordList {
        let nameSource = (lhs.renamedAt, lhs.name) > (rhs.renamedAt, rhs.name) ? lhs : rhs
        let leftFirst = lhs.updatedAt == rhs.updatedAt
            ? rhs.wordIDs.lexicographicallyPrecedes(lhs.wordIDs)
            : lhs.updatedAt > rhs.updatedAt
        var result = nameSource
        result.createdAt = min(lhs.createdAt, rhs.createdAt)
        result.updatedAt = max(lhs.updatedAt, rhs.updatedAt)
        result.renamedAt = max(lhs.renamedAt, rhs.renamedAt)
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
