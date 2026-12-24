import Foundation

/// Device-independent snapshot of the state CloudKit syncs.
struct CloudUserState: Equatable, Codable {
    var learned: [String: Date] = [:]
    var missed: [String: Date] = [:]
    var skipped: [String] = []
    var currentStreak: Int = 0
    var bestStreak: Int = 0
    var lastLearnedDropDay: Date?
    var learnedDays: Set<String>?
    var lists: [WordList] = []
    var tombstones: [CloudListTombstone] = []

    func normalized() -> CloudUserState {
        var next = self
        next.skipped = Array(Set(skipped)).sorted()
        next.lists = lists.sorted { $0.id.uuidString < $1.id.uuidString }
        next.tombstones = tombstones.sorted { $0.listID.uuidString < $1.listID.uuidString }
        return next
    }
}

struct CloudListTombstone: Equatable, Codable {
    var listID: UUID
    var deletedAt: Date
}

enum CloudSyncStatus: Equatable {
    case unavailable
    case on
    case syncing

    var label: String {
        switch self {
        case .unavailable: return "Unavailable"
        case .on: return "On"
        case .syncing: return "Syncing"
        }
    }
}

enum CloudAccountAvailability: Equatable {
    case available
    case noAccount
    case restricted
    case couldNotDetermine
    case unavailable
}
