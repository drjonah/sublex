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
}

struct ListsState: Codable, Equatable {
    var lists: [WordList] = []
}
