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
        /// Missing in words pinned before themes.
        var theme: ColorTheme?

        var metaLine: String {
            [phonetic, partOfSpeech].filter { !$0.isEmpty }.joined(separator: " · ")
        }
    }

    /// Calendar day this activity represents, as `yyyy-MM-dd`.
    var dayID: String
}

extension SublexWordAttributes.ContentState {
    static let definitionLimit = 88

    static func make(word: Word, isLearned: Bool, date: Date, theme: ColorTheme = .mono,
                     calendar: Calendar = .current) -> Self {
        Self(
            word: word.word,
            phonetic: word.phonetic,
            partOfSpeech: word.tag,
            shortDefinition: word.definition.firstSentence(limit: definitionLimit),
            dateLabel: dateLabel(for: date, calendar: calendar),
            isLearned: isLearned,
            theme: theme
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
}
