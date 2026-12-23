import Foundation

enum WordFeed {
    static func decode(_ data: Data) throws -> [Word] {
        let words = try JSONDecoder().decode([Word].self, from: data)
        var ids = Set<String>()
        for word in words {
            let fields = [word.id, word.word, word.phonetic, word.partOfSpeech, word.definition, word.example]
            guard ids.insert(word.id).inserted, fields.allSatisfy(hasText),
                  word.respelling.map(hasText) ?? true,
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

    static func merging(_ base: [Word], with additions: [Word]) -> [Word] {
        var known = Set(base.map(\.id))
        return base + additions.filter { known.insert($0.id).inserted }
    }

    static func bundled(in bundle: Bundle = .main) -> [Word] {
        guard let url = bundle.url(forResource: "words", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let words = try? decode(data) else { return [] }
        return words
    }
}
