import Foundation

/// App Store Connect achievement identifiers. Keep these byte-for-byte with the catalog.
enum SublexAchievement: String, CaseIterable {
    case streak7 = "sublex.streak.7"
    case streak30 = "sublex.streak.30"
    case streak100 = "sublex.streak.100"
    case words10 = "sublex.words.10"
    case words50 = "sublex.words.50"
    case words100 = "sublex.words.100"
    case words365 = "sublex.words.365"
    case reviewPerfect = "sublex.review.perfect"

    var target: Int {
        switch self {
        case .streak7: return 7
        case .streak30: return 30
        case .streak100: return 100
        case .words10: return 10
        case .words50: return 50
        case .words100: return 100
        case .words365: return 365
        case .reviewPerfect: return 1
        }
    }
}

struct AchievementProgress: Equatable {
    var achievement: SublexAchievement
    var percentComplete: Double

    var id: String { achievement.rawValue }
}

/// Pure progress math. GameKit reporting stays outside this type.
enum AchievementEvaluator {
    static func percentComplete(
        for achievement: SublexAchievement,
        bestStreak: Int,
        learnedCount: Int,
        perfectReviewSessions: Int
    ) -> Double {
        let value: Int
        switch achievement {
        case .streak7, .streak30, .streak100:
            value = bestStreak
        case .words10, .words50, .words100, .words365:
            value = learnedCount
        case .reviewPerfect:
            value = perfectReviewSessions
        }
        return min(100, max(0, Double(value) / Double(achievement.target) * 100))
    }

    static func allProgress(bestStreak: Int, learnedCount: Int, perfectReviewSessions: Int) -> [AchievementProgress] {
        SublexAchievement.allCases.map { achievement in
            AchievementProgress(
                achievement: achievement,
                percentComplete: percentComplete(
                    for: achievement,
                    bestStreak: bestStreak,
                    learnedCount: learnedCount,
                    perfectReviewSessions: perfectReviewSessions
                )
            )
        }
    }

    /// Progress that exceeds the percentages already stored by Game Center.
    static func advanced(_ progress: [AchievementProgress], beyond stored: [String: Double]) -> [AchievementProgress] {
        progress.filter { $0.percentComplete > (stored[$0.id] ?? 0) }
    }
}
