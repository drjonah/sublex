import Foundation

enum WidgetDisplay: String, Codable, CaseIterable, Identifiable {
    case wordAndDefinition
    case wordOnly
    var id: String { rawValue }
    var title: String {
        switch self {
        case .wordAndDefinition: return "Word + Definition"
        case .wordOnly: return "Word only"
        }
    }
}

/// Home Screen widget payload written by the app and read by `SublexWidgetExtension`.
struct WidgetSnapshot: Codable, Equatable {
    var word: String
    var partOfSpeech: String
    var definition: String
    var isLearned: Bool
    var display: WidgetDisplay
    var updatedAt: Date

    var showsDefinition: Bool { display == .wordAndDefinition }

    /// Lock Screen inline family: the word alone.
    var lockScreenInlineText: String { word }

    var lockScreenWord: String { word }

    /// First sentence of the definition, capped for the rectangular Lock Screen slot.
    var lockScreenDefinition: String {
        guard showsDefinition else { return "" }
        let trimmed = definition.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        let sentence: String
        if let end = trimmed.firstIndex(of: ".") {
            sentence = String(trimmed[...end]).trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            sentence = trimmed
        }
        if sentence.count <= 72 { return sentence }
        let clipped = sentence.prefix(69).trimmingCharacters(in: .whitespacesAndNewlines)
        return clipped + "…"
    }

    static let placeholder = WidgetSnapshot(
        word: "laconic",
        partOfSpeech: "adj.",
        definition: "Using very few words; brief and to the point.",
        isLearned: false,
        display: .wordAndDefinition,
        updatedAt: Date(timeIntervalSince1970: 0)
    )

    static func make(word: Word?, isLearned: Bool, display: WidgetDisplay, now: Date = Date()) -> WidgetSnapshot {
        guard let word else {
            return WidgetSnapshot(
                word: "Sublex",
                partOfSpeech: "",
                definition: "Open the app for today's word.",
                isLearned: true,
                display: display,
                updatedAt: now
            )
        }
        return WidgetSnapshot(
            word: word.word,
            partOfSpeech: word.tag,
            definition: word.definition,
            isLearned: isLearned,
            display: display,
            updatedAt: now
        )
    }
}
