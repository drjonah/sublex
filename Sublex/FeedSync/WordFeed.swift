import Foundation

enum WordFeed {
    static func decode(_ data: Data) throws -> [Word] {
        let words = try JSONDecoder().decode([Word].self, from: data)
        var ids = Set<String>()
        for word in words {
            guard ids.insert(word.id).inserted, !word.id.isEmpty, !word.word.isEmpty,
                  !word.definition.isEmpty, !word.links.isEmpty,
                  word.links.allSatisfy({ $0.url.scheme == "https" && $0.url.host != nil }) else {
                throw CocoaError(.fileReadCorruptFile)
            }
        }
        return words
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
