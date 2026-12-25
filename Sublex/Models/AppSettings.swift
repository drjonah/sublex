import Foundation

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
    // Missing on upgrades. Preserve the existing system authorization in that case.
    var remindersEnabled: Bool?
    var nudgeIntensity: NudgeIntensity = .normal
    var quietStartHour: Int = 22
    var quietStartMinute: Int = 0
    var quietEndHour: Int = 7
    var quietEndMinute: Int = 0
    var widgetDisplay: WidgetDisplay = .wordAndDefinition
    /// Missing on upgrades. Treat `nil` as On.
    var dynamicIslandEnabled: Bool?
    /// Missing on upgrades. Treat `nil` as On.
    var gameCenterEnabled: Bool?

    static let `default` = AppSettings()

    var dropTimeInterval: TimeInterval {
        TimeInterval(dropHour * 3600 + dropMinute * 60)
    }

    var dropTimeDate: Date {
        get { Self.time(hour: dropHour, minute: dropMinute) }
        set { (dropHour, dropMinute) = Self.hourAndMinute(newValue) }
    }

    var quietStartDate: Date {
        get { Self.time(hour: quietStartHour, minute: quietStartMinute) }
        set { (quietStartHour, quietStartMinute) = Self.hourAndMinute(newValue) }
    }

    var quietEndDate: Date {
        get { Self.time(hour: quietEndHour, minute: quietEndMinute) }
        set { (quietEndHour, quietEndMinute) = Self.hourAndMinute(newValue) }
    }

    var quietHours: QuietHours {
        QuietHours(startHour: quietStartHour, startMinute: quietStartMinute, endHour: quietEndHour, endMinute: quietEndMinute)
    }

    var showsDynamicIsland: Bool {
        get { dynamicIslandEnabled ?? true }
        set { dynamicIslandEnabled = newValue }
    }

    var usesGameCenter: Bool {
        get { gameCenterEnabled ?? true }
        set { gameCenterEnabled = newValue }
    }

    private static func time(hour: Int, minute: Int) -> Date {
        Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date()
    }

    private static func hourAndMinute(_ date: Date) -> (Int, Int) {
        let calendar = Calendar.current
        return (calendar.component(.hour, from: date), calendar.component(.minute, from: date))
    }
}

extension AppearanceMode: Codable {}
