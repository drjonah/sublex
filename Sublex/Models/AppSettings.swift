import Foundation

enum WordMix: String, Codable, CaseIterable, Identifiable {
    case both
    case vocab
    case culture

    var id: String { rawValue }

    var title: String {
        switch self {
        case .both: return "Vocab + Culture"
        case .vocab: return "Vocab only"
        case .culture: return "Culture only"
        }
    }

    func allows(_ category: WordCategory) -> Bool {
        switch self {
        case .both: return true
        case .vocab: return category == .vocab
        case .culture: return category == .culture
        }
    }
}

enum NudgeIntensity: String, Codable, CaseIterable, Identifiable {
    case gentle, normal, relentless
    var id: String { rawValue }
    var title: String {
        switch self {
        case .gentle: return "Once daily"
        case .normal: return "Three times daily"
        case .relentless: return "Every two hours"
        }
    }
}

/// Persisted local preferences.
struct AppSettings: Codable, Equatable {
    var appearance: AppearanceMode = .system
    var pronunciationStyle: PronunciationStyle?
    var dropHour: Int = 7
    var dropMinute: Int = 0
    var wordMix: WordMix = .both
    // Missing on upgrades. Preserve the existing system authorization in that case.
    var remindersEnabled: Bool?
    var nudgeIntensity: NudgeIntensity = .normal
    var quietStartHour: Int = 22
    var quietStartMinute: Int = 0
    var quietEndHour: Int = 7
    var quietEndMinute: Int = 0
    var widgetDisplay: WidgetDisplay = .wordAndDefinition

    static let `default` = AppSettings()

    var dropTimeInterval: TimeInterval {
        TimeInterval(dropHour * 3600 + dropMinute * 60)
    }

    var dropTimeDate: Date {
        Calendar.current.date(bySettingHour: dropHour, minute: dropMinute, second: 0, of: Date()) ?? Date()
    }

    var quietStartDate: Date {
        Calendar.current.date(bySettingHour: quietStartHour, minute: quietStartMinute, second: 0, of: Date()) ?? Date()
    }

    var quietEndDate: Date {
        Calendar.current.date(bySettingHour: quietEndHour, minute: quietEndMinute, second: 0, of: Date()) ?? Date()
    }
}

extension AppearanceMode: Codable {}
