import Foundation

enum WordFeed {
    static func decode(_ data: Data) throws -> [Word] {
        try JSONDecoder().decode([Word].self, from: data)
    }

    static func bundled(in bundle: Bundle = .main) -> [Word] {
        guard let url = bundle.url(forResource: "words", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let words = try? decode(data) else { return [] }
        return words
    }
}
