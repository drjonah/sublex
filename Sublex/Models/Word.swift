import Foundation

enum WordCategory: String, Codable, Equatable {
    case vocab
    case culture
}

struct WordLink: Codable, Equatable, Hashable {
    let title: String
    let url: URL
}

struct Word: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let word: String
    let phonetic: String
    let partOfSpeech: String
    let category: WordCategory
    let definition: String
    let example: String
    let links: [WordLink]

    var isCulture: Bool { category == .culture }
    var tag: String { isCulture ? "CULTURE" : partOfSpeech }
    /// Archive history uses a lowercase culture label, matching the mockup.
    var historyTag: String { isCulture ? "culture" : partOfSpeech }

    var shareText: String {
        var text = "\(word) \(phonetic) · \(tag)\n\(definition)\n\"\(example)\""
        if let link = links.first { text += "\n\(link.url.absoluteString)" }
        return text
    }
}
