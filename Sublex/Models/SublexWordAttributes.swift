import ActivityKit
import Foundation

/// Shared Live Activity attributes for today's Sublex word.
/// Compiled into both the app and `SublexWidgetExtension`.
struct SublexWordAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable, Sendable {
        var word: String
        var phonetic: String
        var partOfSpeech: String
        var shortDefinition: String
        var dateLabel: String
        var isLearned: Bool

        var metaLine: String {
            [phonetic, partOfSpeech].filter { !$0.isEmpty }.joined(separator: " · ")
        }
    }

    /// Calendar day this activity represents, as `yyyy-MM-dd`.
    var dayID: String
    var scheduledStart: Date?

    static func dayID(for date: Date, calendar: Calendar = .current) -> String {
        var civil = Calendar(identifier: .gregorian)
        civil.timeZone = calendar.timeZone
        let parts = civil.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}

extension SublexWordAttributes.ContentState {
    static let definitionLimit = 88

    static func make(word: Word, isLearned: Bool, date: Date, calendar: Calendar = .current) -> Self {
        Self(
            word: word.word,
            phonetic: word.phonetic,
            partOfSpeech: word.tag,
            shortDefinition: shortDefinition(from: word.definition),
            dateLabel: dateLabel(for: date, calendar: calendar),
            isLearned: isLearned
        )
    }

    static func dateLabel(for date: Date, calendar: Calendar = .current) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "MMM d"
        return formatter.string(from: date).uppercased()
    }

    /// First sentence, capped so Dynamic Island and Lock Screen stay uncluttered.
    static func shortDefinition(from definition: String) -> String {
        let trimmed = definition.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        let sentence: String
        if let end = trimmed.firstIndex(of: ".") {
            sentence = String(trimmed[...end]).trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            sentence = trimmed
        }
        if sentence.count <= definitionLimit { return sentence }
        let clipped = sentence.prefix(definitionLimit - 1).trimmingCharacters(in: .whitespacesAndNewlines)
        return clipped + "…"
    }
}

/// Pure Live Activity lifecycle used by the manager and unit tests.
enum LiveActivityTransition: Equatable {
    case present(SublexWordAttributes.ContentState)
    case dismiss
}

enum LiveActivityLifecycle {
    /// Preference defaults to On when the stored value is missing.
    static func isPreferenceEnabled(_ stored: Bool?) -> Bool {
        stored ?? true
    }

    static func transition(
        preferenceEnabled: Bool,
        activitiesEnabled: Bool,
        word: Word?,
        isLearned: Bool,
        isSkipped: Bool,
        date: Date,
        calendar: Calendar = .current
    ) -> LiveActivityTransition {
        guard preferenceEnabled, activitiesEnabled, let word, !isLearned, !isSkipped else {
            return .dismiss
        }
        return .present(.make(word: word, isLearned: false, date: date, calendar: calendar))
    }
}
