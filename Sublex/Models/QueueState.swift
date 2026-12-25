import Foundation

/// Progress is local to the learner. The primary word is determined by the feed.
struct QueueState: Codable, Equatable {
    // Unused. Older builds cannot open a progress file without it.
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
    /// Missing on upgrades. Count of completed 5/5 flashcard sessions with no retries.
    var perfectReviewCount: Int?

    var isCurrentLearned: Bool {
        // A word can recur in a later rotation, so the assigned day needs credit. An
        // update or a new pin can also replace a word after its day was credited.
        guard let currentID, currentDropDay != nil else { return false }
        return lastLearnedDropDay == currentDropDay && learned[currentID] != nil
    }
}
