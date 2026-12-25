import Foundation

enum WordCategory: String, Codable, Equatable {
    case vocab
    case culture
}

enum PronunciationStyle: String, Codable {
    case simple, ipa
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
    // Older cached entries only have IPA.
    var respelling: String?
    /// Optional pin (`YYYY-MM-DD`) so a curated word can occupy that local calendar date.
    var date: String?

    var isCulture: Bool { category == .culture }
    var tag: String { isCulture ? "CULTURE" : partOfSpeech }
    /// Archive history uses a lowercase culture label, matching the mockup.
    var historyTag: String { isCulture ? "culture" : partOfSpeech }

    func pronunciation(_ style: PronunciationStyle) -> String {
        guard style == .simple, let respelling, !respelling.isEmpty else { return phonetic }
        return respelling
    }

    func shareText(_ style: PronunciationStyle) -> String {
        var text = "\(word) · \(pronunciation(style)) · \(tag)\n\(definition)\n\"\(example)\""
        if let link = links.first { text += "\n\(link.url.absoluteString)" }
        return text
    }
}

extension String {
    /// First sentence, capped so widgets and Live Activities stay uncluttered.
    func firstSentence(limit: Int) -> String {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        let sentence = trimmed.firstIndex(of: ".").map { String(trimmed[...$0]) } ?? trimmed
        guard sentence.count > limit else { return sentence }
        return sentence.prefix(limit - 1).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }
}
