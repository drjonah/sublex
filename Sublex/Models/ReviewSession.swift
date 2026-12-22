import Foundation

struct ReviewRecord: Codable, Equatable, Hashable {
    var lastReviewedAt: Date?
    var missCount: Int

    static let fresh = ReviewRecord(lastReviewedAt: nil, missCount: 0)
}

struct ReviewState: Codable, Equatable {
    var records: [String: ReviewRecord] = [:]
}

/// Pure flashcard session. Selection and scoring stay independent of SwiftUI.
struct ReviewSession: Equatable {
    static let defaultLimit = 5

    private(set) var queue: [String]
    private(set) var index: Int
    private(set) var revealed: Bool
    private(set) var completedIDs: [String]
    private(set) var missedIDs: Set<String>
    let plannedCount: Int

    var currentID: String? {
        guard queue.indices.contains(index) else { return nil }
        return queue[index]
    }

    var isEmpty: Bool { plannedCount == 0 }
    var isComplete: Bool { !isEmpty && index >= queue.count }
    var position: Int {
        if isComplete { return plannedCount }
        return min(index + 1, max(queue.count, 1))
    }
    var total: Int { max(queue.count, plannedCount) }
    var progressLabel: String {
        guard !isEmpty else { return "" }
        if isComplete { return "\(plannedCount) of \(plannedCount)" }
        return "\(position) of \(total)"
    }
    var progress: Double {
        guard total > 0 else { return 0 }
        if isComplete { return 1 }
        return Double(index) / Double(total)
    }

    static func select(
        learned: [String: Date],
        records: [String: ReviewRecord],
        limit: Int = defaultLimit
    ) -> [String] {
        learned.keys.sorted { lhs, rhs in
            let left = priority(id: lhs, learnedAt: learned[lhs] ?? .distantPast, record: records[lhs] ?? .fresh)
            let right = priority(id: rhs, learnedAt: learned[rhs] ?? .distantPast, record: records[rhs] ?? .fresh)
            if left != right { return left < right }
            return lhs < rhs
        }
        .prefix(max(0, limit))
        .map { $0 }
    }

    static func start(
        learned: [String: Date],
        records: [String: ReviewRecord],
        limit: Int = defaultLimit
    ) -> ReviewSession {
        let ids = select(learned: learned, records: records, limit: limit)
        return ReviewSession(
            queue: ids,
            index: 0,
            revealed: false,
            completedIDs: [],
            missedIDs: [],
            plannedCount: ids.count
        )
    }

    mutating func reveal() {
        guard currentID != nil else { return }
        revealed = true
    }

    /// Re-queues the current word and raises its miss count for later sessions.
    mutating func forgot(records: inout [String: ReviewRecord]) {
        guard let id = currentID else { return }
        var record = records[id] ?? .fresh
        record.missCount += 1
        records[id] = record
        missedIDs.insert(id)
        let later = queue.suffix(from: min(index + 1, queue.count))
        if !later.contains(id) {
            queue.append(id)
        }
        index += 1
        revealed = false
    }

    /// Marks the current word reviewed and advances.
    mutating func gotIt(records: inout [String: ReviewRecord], now: Date) {
        guard let id = currentID else { return }
        var record = records[id] ?? .fresh
        record.lastReviewedAt = now
        record.missCount = max(0, record.missCount - 1)
        records[id] = record
        completedIDs.append(id)
        index += 1
        revealed = false
    }

    /// Lower sorts first. Unreviewed, then previously missed, then least recently reviewed.
    private static func priority(id: String, learnedAt: Date, record: ReviewRecord) -> Priority {
        let unreviewed = record.lastReviewedAt == nil
        return Priority(
            bucket: unreviewed ? 0 : (record.missCount > 0 ? 1 : 2),
            missRank: -record.missCount,
            reviewedAt: record.lastReviewedAt ?? .distantPast,
            learnedAt: learnedAt,
            id: id
        )
    }

    private struct Priority: Comparable {
        var bucket: Int
        var missRank: Int
        var reviewedAt: Date
        var learnedAt: Date
        var id: String

        static func < (lhs: Priority, rhs: Priority) -> Bool {
            if lhs.bucket != rhs.bucket { return lhs.bucket < rhs.bucket }
            if lhs.missRank != rhs.missRank { return lhs.missRank < rhs.missRank }
            if lhs.reviewedAt != rhs.reviewedAt { return lhs.reviewedAt < rhs.reviewedAt }
            if lhs.learnedAt != rhs.learnedAt { return lhs.learnedAt < rhs.learnedAt }
            return lhs.id < rhs.id
        }
    }
}
