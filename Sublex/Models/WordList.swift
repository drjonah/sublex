import Foundation

struct WordList: Codable, Identifiable, Equatable, Hashable {
    var id: UUID
    var name: String
    var wordIDs: [String]
    var createdAt: Date
    /// Last local or merged edit. Older files omit this and fall back to `createdAt`.
    var updatedAt: Date
    var renamedAt: Date
    // Retain removal dates, too. A stale copy must not restore a removed word.
    var membershipChanges: [String: Date] = [:]

    init(id: UUID = UUID(), name: String, wordIDs: [String] = [], createdAt: Date = Date(), updatedAt: Date? = nil) {
        self.id = id
        self.name = name
        self.wordIDs = wordIDs
        self.createdAt = createdAt
        self.updatedAt = updatedAt ?? createdAt
        self.renamedAt = updatedAt ?? createdAt
    }

    var wordCount: Int { wordIDs.count }

    func contains(_ wordID: String) -> Bool { wordIDs.contains(wordID) }

    enum CodingKeys: String, CodingKey {
        case id, name, wordIDs, createdAt, updatedAt, renamedAt, membershipChanges
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        wordIDs = try container.decode([String].self, forKey: .wordIDs)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        renamedAt = try container.decodeIfPresent(Date.self, forKey: .renamedAt) ?? createdAt
        membershipChanges = try container.decodeIfPresent([String: Date].self, forKey: .membershipChanges) ?? [:]
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? createdAt
    }
}

struct ListsState: Codable, Equatable {
    var lists: [WordList] = []
    var tombstones: [CloudListTombstone]?
}
