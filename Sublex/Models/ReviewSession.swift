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
    /// Sharp Recall requires a full five-card deck and no Again ratings.
    var isPerfectFiveCardSession: Bool {
        isComplete && plannedCount == Self.defaultLimit && missedIDs.isEmpty
    }
    var position: Int { min(index + 1, plannedCount) }
    var total: Int { plannedCount }
    var progressLabel: String {
        guard !isEmpty else { return "" }
        if index >= plannedCount && !isComplete {
            return "Retry \(index - plannedCount + 1) of \(queue.count - plannedCount)"
        }
        return "\(position) of \(total)"
    }
    var progress: Double {
        guard total > 0 else { return 0 }
        if isComplete { return 1 }
        return Double(index) / Double(queue.count)
    }

    static func select(
        learned: [String: Date],
        records: [String: ReviewRecord],
        limit: Int = defaultLimit
    ) -> [String] {
        guard limit > 0 else { return [] }
        // Keep just the small review deck, ranking each word once.
        var deck: [Priority] = []
        deck.reserveCapacity(min(limit, learned.count))
        for (id, date) in learned {
            let candidate = priority(id: id, learnedAt: date, record: records[id] ?? .fresh)
            if deck.count == limit, let last = deck.last {
                guard candidate < last else { continue }
                deck.removeLast()
            }
            let rank = deck.firstIndex { candidate < $0 } ?? deck.endIndex
            deck.insert(candidate, at: rank)
        }
        return deck.map(\.id)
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
        // Give each card one retry. A second miss carries over to the next session.
        if missedIDs.insert(id).inserted {
            queue.append(id)
        } else {
            completedIDs.append(id)
        }
        index += 1
        revealed = false
    }

    /// Marks the current word reviewed and advances.
    mutating func gotIt(records: inout [String: ReviewRecord], now: Date) {
        guard let id = currentID else { return }
        var record = records[id] ?? .fresh
        record.lastReviewedAt = now
        if !missedIDs.contains(id) { record.missCount = max(0, record.missCount - 1) }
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

enum FlashcardAnswer {
    case again, gotIt

    static func swipe(x: CGFloat, y: CGFloat, width: CGFloat) -> Self? {
        guard width > 0, abs(x) >= width / 2, abs(x) > abs(y) else { return nil }
        return x > 0 ? .gotIt : .again
    }
}

/// Lock the gesture to its first deliberate direction. Vertical scrolling
/// stays independent, and a horizontal drag can cross center repeatedly.
struct FlashcardDrag {
    private var horizontal: Bool?
    private var verticalDistance: CGFloat = 0
    private(set) var offset: CGFloat = 0

    mutating func update(_ translation: CGSize) {
        let x = translation.width, y = translation.height
        if horizontal == nil, max(abs(x), abs(y)) >= 8 {
            horizontal = abs(x) > abs(y)
        }
        offset = horizontal == true ? x : 0
        verticalDistance = y
    }

    func answer(width: CGFloat) -> FlashcardAnswer? {
        FlashcardAnswer.swipe(x: offset, y: verticalDistance, width: width)
    }
}
