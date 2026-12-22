import Foundation

/// A daily word is either learned or returned to the queue at the next drop.
struct QueueState: Codable, Equatable {
    var unseen: [String] = []
    var learned: [String: Date] = [:]
    // Preserve exclusions from versions that allowed skipping.
    var skipped: [String] = []
    var currentID: String?
    var currentDropDay: Date?
    // Optional for compatibility with 1.0 progress. The engine backfills the best once.
    var missed: [String: Date]?
    var bestStreak: Int?
    var streak: Int = 0
    var lastLearnedDropDay: Date?

    var isCurrentLearned: Bool {
        currentID.map { learned[$0] != nil } ?? false
    }
}
