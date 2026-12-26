import Foundation

enum WidgetDisplay: String, Codable {
    case wordAndDefinition
    case wordOnly
}

/// Home Screen widget payload written by the app and read by `SublexWidgetExtension`.
struct WidgetSnapshot: Codable, Equatable {
    var word: String
    var partOfSpeech: String
    var definition: String
    var isLearned: Bool
    var display: WidgetDisplay
    var updatedAt: Date
    // Missing in snapshots saved before themes.
    var theme: ColorTheme?
    var appearance: AppearanceMode?

    var showsDefinition: Bool { display == .wordAndDefinition }

    /// Short definition for the rectangular Lock Screen slot.
    var lockScreenDefinition: String {
        showsDefinition ? definition.firstSentence(limit: 72) : ""
    }

    /// Without its background, as in StandBy, the widget sits on black and needs light text.
    func palette(systemIsDark: Bool, showsBackground: Bool) -> Palette {
        let isDark = !showsBackground || (appearance ?? .system).isDark(system: systemIsDark)
        return (theme ?? .mono).palette(dark: isDark)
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
