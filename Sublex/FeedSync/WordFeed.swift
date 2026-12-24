import Foundation

enum WordFeed {
    static func decode(_ data: Data) throws -> [Word] {
        let words = try JSONDecoder().decode([Word].self, from: data)
        var ids = Set<String>()
        var dates = Set<String>()
        for word in words {
            let fields = [word.id, word.word, word.phonetic, word.partOfSpeech, word.definition, word.example]
            guard ids.insert(word.id).inserted, fields.allSatisfy(hasText),
                  word.respelling.map(hasText) ?? true,
                  word.date.map({ QueueEngine.isCalendarDate($0) && dates.insert($0).inserted }) ?? true,
                  !word.links.isEmpty, word.links.allSatisfy({
                      hasText($0.title) && $0.url.scheme == "https" && $0.url.host?.isEmpty == false
                  }) else {
                throw CocoaError(.fileReadCorruptFile)
            }
        }
        return words
    }

    private static func hasText(_ value: String) -> Bool {
        !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Keep bundled definitions and order. A newer feed can revise or remove date pins.
    static func merging(_ base: [Word], with additions: [Word]) -> [Word] {
        let remote = Dictionary(uniqueKeysWithValues: additions.map { ($0.id, $0) })
        let known = Set(base.map(\.id))
        let updated = base.map { word in
            var copy = word
            if let replacement = remote[word.id] { copy.date = replacement.date }
            return copy
        }
        return updated + additions.filter { !known.contains($0.id) }
    }

    static func bundled(in bundle: Bundle = .main) -> [Word] {
        guard let url = bundle.url(forResource: "words", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let words = try? decode(data) else { return [] }
        return words
    }
}
