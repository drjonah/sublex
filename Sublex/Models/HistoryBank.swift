import Foundation

struct HistoryEntry: Identifiable, Equatable {
    var id: String { word.id }
    let word: Word
    let learnedAt: Date
}

enum HistoryFilter: String, CaseIterable, Identifiable, Equatable {
    case all
    case noun
    case verb
    case adjective
    case culture
    case thisWeek
    case thisMonth

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "All"
        case .noun: return "Noun"
        case .verb: return "Verb"
        case .adjective: return "Adj"
        case .culture: return "Culture"
        case .thisWeek: return "This week"
        case .thisMonth: return "This month"
        }
    }
}

/// Pure history queries. Skipped words never appear because they are absent from `learned`.
enum HistoryBank {
    static func entries(
        learned: [String: Date],
        words: [String: Word],
        query: String = "",
        filter: HistoryFilter = .all,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [HistoryEntry] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return learned.compactMap { id, date -> HistoryEntry? in
            guard let word = words[id] else { return nil }
            guard matchesFilter(word, learnedAt: date, filter: filter, now: now, calendar: calendar) else { return nil }
            if !needle.isEmpty, !matchesQuery(word, learnedAt: date, needle: needle, calendar: calendar) {
                return nil
            }
            return HistoryEntry(word: word, learnedAt: date)
        }
        .sorted { lhs, rhs in
            if lhs.learnedAt != rhs.learnedAt { return lhs.learnedAt > rhs.learnedAt }
            return lhs.word.word.localizedCaseInsensitiveCompare(rhs.word.word) == .orderedAscending
        }
    }

    static func matchesQuery(_ word: Word, learnedAt: Date, needle: String, calendar: Calendar) -> Bool {
        haystack(word, learnedAt: learnedAt, calendar: calendar).contains(needle)
    }

    static func matchesFilter(
        _ word: Word,
        learnedAt: Date,
        filter: HistoryFilter,
        now: Date,
        calendar: Calendar
    ) -> Bool {
        switch filter {
        case .all:
            return true
        case .noun:
            return partKind(word) == .noun
        case .verb:
            return partKind(word) == .verb
        case .adjective:
            return partKind(word) == .adjective
        case .culture:
            return word.isCulture
        case .thisWeek:
            guard let interval = calendar.dateInterval(of: .weekOfYear, for: now) else { return false }
            return interval.contains(learnedAt)
        case .thisMonth:
            return calendar.isDate(learnedAt, equalTo: now, toGranularity: .month)
        }
    }

    static func dateSearchStrings(_ date: Date, calendar: Calendar) -> [String] {
        let formats = ["MMM", "MMMM", "MMM d", "MMMM d", "d MMM", "d MMMM", "MMM d, yyyy", "MMMM d, yyyy"]
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        return formats.map { format in
            formatter.dateFormat = format
            return formatter.string(from: date)
        }
    }

    private static func haystack(_ word: Word, learnedAt: Date, calendar: Calendar) -> String {
        var parts = [
            word.word,
            word.definition,
            word.partOfSpeech,
            word.tag,
            word.historyTag
        ]
        parts.append(contentsOf: partOfSpeechAliases(word))
        parts.append(contentsOf: dateSearchStrings(learnedAt, calendar: calendar))
        return parts.joined(separator: " ").lowercased()
    }

    private enum PartKind { case noun, verb, adjective, culture, other }

    private static func partKind(_ word: Word) -> PartKind {
        if word.isCulture { return .culture }
        let pos = word.partOfSpeech.lowercased()
        if pos.hasPrefix("n") { return .noun }
        if pos.hasPrefix("v") { return .verb }
        if pos.hasPrefix("adj") { return .adjective }
        return .other
    }

    private static func partOfSpeechAliases(_ word: Word) -> [String] {
        switch partKind(word) {
        case .noun: return ["noun", "n", "n."]
        case .verb: return ["verb", "v", "v."]
        case .adjective: return ["adj", "adj.", "adjective"]
        case .culture: return ["culture", "cult"]
        case .other: return []
        }
    }
}
