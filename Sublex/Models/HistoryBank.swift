import Foundation

struct HistoryEntry: Identifiable, Equatable {
    var id: String { word.id }
    let word: Word
    let date: Date
    let missed: Bool
}

enum HistoryFilter: String, CaseIterable, Identifiable, Equatable {
    case all
    case noun
    case verb
    case adjective
    case culture
    case missed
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
        case .missed: return "Missed"
        case .thisWeek: return "This week"
        case .thisMonth: return "This month"
        }
    }
}

/// A snapshot rebuilt only when history, the catalog or the calendar changes.
struct HistoryBank {
    private let rows: [HistoryEntry]
    private let searchable: [String]
    private let calendar: Calendar

    init(learned: [String: Date], missed: [String: Date] = [:], words: [String: Word], calendar: Calendar = .current) {
        self.calendar = calendar
        let dates = missed.merging(learned) { _, learnedOn in learnedOn }
        let sorted = dates.compactMap { id, date -> HistoryEntry? in
            guard let word = words[id] else { return nil }
            return HistoryEntry(word: word, date: date, missed: learned[id] == nil)
        }.sorted { lhs, rhs in
            if lhs.date != rhs.date { return lhs.date > rhs.date }
            return lhs.word.word.localizedCaseInsensitiveCompare(rhs.word.word) == .orderedAscending
        }
        rows = sorted
        searchable = sorted.map { Self.haystack($0.word, learnedAt: $0.date, calendar: calendar) }
    }

    func results(query: String = "", filter: HistoryFilter = .all, now: Date = Date()) -> [HistoryEntry] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if needle.isEmpty && filter == .all { return rows }
        let interval: DateInterval?
        switch filter {
        case .thisWeek: interval = calendar.dateInterval(of: .weekOfYear, for: now)
        case .thisMonth: interval = calendar.dateInterval(of: .month, for: now)
        default: interval = nil
        }
        return rows.indices.compactMap { index in
            let entry = rows[index]
            if let interval, !(interval.start..<interval.end).contains(entry.date) { return nil }
            if filter == .missed && !entry.missed { return nil }
            if Self.kinds.contains(filter) && Self.kind(entry.word) != filter { return nil }
            return needle.isEmpty || searchable[index].contains(needle) ? entry : nil
        }
    }

    private static let kinds: [HistoryFilter] = [.noun, .verb, .adjective, .culture]

    private static let english: [[String]] = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US")
        return zip(calendar.shortMonthSymbols, calendar.monthSymbols).map { [$0, $1] }
    }()

    private static func dateSearchStrings(_ date: Date, calendar: Calendar) -> [String] {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        guard let day = parts.day, let month = parts.month, let year = parts.year,
              english.indices.contains(month - 1) else { return [] }
        return english[month - 1].flatMap { ["\($0) \(day), \(year)", "\(day) \($0)"] }
    }

    private static func haystack(_ word: Word, learnedAt: Date, calendar: Calendar) -> String {
        var parts = [
            word.word,
            word.definition,
            word.partOfSpeech,
            word.tag,
            word.historyTag
        ]
        parts.append(contentsOf: aliases(word))
        parts.append(contentsOf: dateSearchStrings(learnedAt, calendar: calendar))
        return parts.joined(separator: " ").lowercased()
    }

    /// The filter that matches a word's part of speech, if any.
    private static func kind(_ word: Word) -> HistoryFilter? {
        if word.isCulture { return .culture }
        let pos = word.partOfSpeech.lowercased()
        if pos.hasPrefix("n") { return .noun }
        if pos.hasPrefix("v") { return .verb }
        if pos.hasPrefix("adj") { return .adjective }
        return nil
    }

    private static func aliases(_ word: Word) -> [String] {
        switch kind(word) {
        case .noun: return ["noun", "n", "n."]
        case .verb: return ["verb", "v", "v."]
        case .adjective: return ["adj", "adj.", "adjective"]
        case .culture: return ["culture", "cult"]
        default: return []
        }
    }
}
