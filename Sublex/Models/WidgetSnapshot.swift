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
