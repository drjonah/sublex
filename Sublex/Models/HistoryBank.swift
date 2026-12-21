import Foundation

struct HistoryEntry: Identifiable, Equatable {
    var id: String { word.id }
    let word: Word
    let learnedAt: Date
}

/// Pure history queries. Skipped words never appear because they are absent from `learned`.
enum HistoryBank {
    static func entries(learned: [String: Date], words: [String: Word], query: String = "") -> [HistoryEntry] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return learned.compactMap { id, date -> HistoryEntry? in
            guard let word = words[id] else { return nil }
            if !needle.isEmpty {
                let haystack = word.word.lowercased() + " " + word.definition.lowercased()
                guard haystack.contains(needle) else { return nil }
            }
            return HistoryEntry(word: word, learnedAt: date)
        }
        .sorted { lhs, rhs in
            if lhs.learnedAt != rhs.learnedAt { return lhs.learnedAt > rhs.learnedAt }
            return lhs.word.word.localizedCaseInsensitiveCompare(rhs.word.word) == .orderedAscending
        }
    }
}
