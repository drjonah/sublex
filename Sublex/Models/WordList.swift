import Foundation

struct WordList: Codable, Identifiable, Equatable, Hashable {
    var id: UUID
    var name: String
    var wordIDs: [String]
    var createdAt: Date

    init(id: UUID = UUID(), name: String, wordIDs: [String] = [], createdAt: Date = Date()) {
        self.id = id
        self.name = name
        self.wordIDs = wordIDs
        self.createdAt = createdAt
    }

    var wordCount: Int { wordIDs.count }

    func contains(_ wordID: String) -> Bool { wordIDs.contains(wordID) }

    /// Share / copy payload: list name, count, then each word with its definition.
    func formattedText(words: [String: Word]) -> String {
        var lines = [name, "\(wordCount) word\(wordCount == 1 ? "" : "s")", ""]
        for id in wordIDs {
            guard let word = words[id] else { continue }
            lines.append(word.word)
            lines.append(word.definition)
            lines.append("")
        }
        return lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct ListsState: Codable, Equatable {
    var lists: [WordList] = []
}
