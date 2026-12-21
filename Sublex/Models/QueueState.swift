import Foundation

/// Personal queue: unseen -> active (today) -> learned / skipped, or recycled back into unseen.
struct QueueState: Codable, Equatable {
    var unseen: [String] = []
    var learned: [String: Date] = [:]
    var skipped: [String] = []
    var currentID: String?
    var currentDropDay: Date?
    var streak: Int = 0
    var lastLearnedDropDay: Date?

    var isCurrentLearned: Bool {
        currentID.map { learned[$0] != nil } ?? false
    }
}
