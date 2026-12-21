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
        case .gentle: return "Gentle"
        case .normal: return "Normal"
        case .relentless: return "Relentless"
        }
    }
}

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

/// User preferences. Notification and widget fields persist now so M3 can read them unchanged.
struct AppSettings: Codable, Equatable {
    var appearance: AppearanceMode = .system
    var dropHour: Int = 7
    var dropMinute: Int = 0
    var wordMix: WordMix = .both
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
        Calendar.current.date(from: DateComponents(hour: dropHour, minute: dropMinute)) ?? Date()
    }

    var quietStartDate: Date {
        Calendar.current.date(from: DateComponents(hour: quietStartHour, minute: quietStartMinute)) ?? Date()
    }

    var quietEndDate: Date {
        Calendar.current.date(from: DateComponents(hour: quietEndHour, minute: quietEndMinute)) ?? Date()
    }

    var dropTimeLabel: String { Self.timeLabel(hour: dropHour, minute: dropMinute) }

    var quietHoursLabel: String {
        "\(Self.timeLabel(hour: quietStartHour, minute: quietStartMinute)) – \(Self.timeLabel(hour: quietEndHour, minute: quietEndMinute))"
    }

    static func timeLabel(hour: Int, minute: Int) -> String {
        var comps = DateComponents()
        comps.hour = hour
        comps.minute = minute
        let date = Calendar.current.date(from: comps) ?? Date()
        return date.formatted(Date.FormatStyle().hour(.defaultDigits(amPM: .abbreviated)).minute(.twoDigits))
    }
}

extension AppearanceMode: Codable {}
