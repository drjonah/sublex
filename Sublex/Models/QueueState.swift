import Foundation

/// Progress is local to the learner. The primary word is determined by the feed.
struct QueueState: Codable, Equatable {
    var unseen: [String] = []
    var learned: [String: Date] = [:]
    // Preserve exclusions from versions that allowed skipping.
    var skipped: [String] = []
    var currentID: String?
    var currentDropDay: Date?
    // Gregorian date of `currentDropDay`. The stored midnight is a different
    // date once the time zone changes. Missing on upgrades.
    var currentDropDate: String?
    // Optional for compatibility with 1.0 progress. The engine backfills the best once.
    var missed: [String: Date]?
    var bestStreak: Int?
    var streak: Int = 0
    var lastLearnedDropDay: Date?
    // Gregorian drop dates are independent of later time and time zone changes.
    var learnedDays: Set<String>?
    /// IDs skipped on `skipDropDay`. Cleared when the shared calendar day rolls.
    var skippedToday: [String]?
    var skipDropDay: Date?
    /// Missing on upgrades. Count of completed 5/5 flashcard sessions with no retries.
    var perfectReviewCount: Int?

    var isCurrentLearned: Bool {
        // A word can recur in a later rotation. Only credit the assigned day.
        currentID != nil && currentDropDay != nil && lastLearnedDropDay == currentDropDay
    }
}
