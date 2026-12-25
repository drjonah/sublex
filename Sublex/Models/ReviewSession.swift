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
    var progressLabel: String {
        guard !isEmpty else { return "" }
        if index >= plannedCount && !isComplete {
            return "Retry \(index - plannedCount + 1) of \(queue.count - plannedCount)"
        }
        return "\(min(index + 1, plannedCount)) of \(plannedCount)"
    }
    var progress: Double {
        guard !isEmpty else { return 0 }
        if isComplete { return 1 }
        return Double(index) / Double(queue.count)
    }

    static func select(
        learned: [String: Date],
        records: [String: ReviewRecord],
        limit: Int = defaultLimit
    ) -> [String] {
        learned.map { priority(id: $0.key, learnedAt: $0.value, record: records[$0.key] ?? .fresh) }
            .sorted()
            .prefix(max(0, limit))
            .map(\.id)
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
        if missedIDs.insert(id).inserted { queue.append(id) }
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
