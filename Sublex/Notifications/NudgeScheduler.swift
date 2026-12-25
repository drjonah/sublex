import Foundation

struct QuietHours: Equatable {
    var startHour: Int
    var startMinute: Int
    var endHour: Int
    var endMinute: Int

    var startMinutes: Int { startHour * 60 + startMinute }
    var endMinutes: Int { endHour * 60 + endMinute }
}

/// Pure, deterministic schedule of upcoming local notifications.
enum NudgeScheduler {
    static func isInQuietHours(_ date: Date, quietHours: QuietHours, calendar: Calendar = .current) -> Bool {
        let start = quietHours.startMinutes
        let end = quietHours.endMinutes
        guard start != end else { return false }
        let minutes = calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
        if start < end {
            return minutes >= start && minutes < end
        }
        return minutes >= start || minutes < end
    }

    static func dropDate(on day: Date, hour: Int, minute: Int, calendar: Calendar = .current) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: calendar.startOfDay(for: day)) ?? day
    }

    static func nextDropDate(after now: Date, hour: Int, minute: Int, calendar: Calendar = .current) -> Date {
        let todayDrop = dropDate(on: now, hour: hour, minute: minute, calendar: calendar)
        if todayDrop > now { return todayDrop }
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
        return dropDate(on: tomorrow, hour: hour, minute: minute, calendar: calendar)
    }

    private static func candidateDates(drop: Date, intensity: NudgeIntensity, calendar: Calendar) -> [Date] {
        switch intensity {
        case .gentle:
            return [drop]
        case .normal:
            return [0, 3, 7].compactMap { calendar.date(byAdding: .hour, value: $0, to: drop) }
        case .relentless:
            var dates: [Date] = []
            var cursor = drop
            let limit = calendar.date(byAdding: .day, value: 1, to: drop) ?? drop
            while cursor < limit {
                dates.append(cursor)
                guard let next = calendar.date(byAdding: .hour, value: 2, to: cursor) else { break }
                cursor = next
            }
            return dates
        }
    }
}

struct Reminder: Equatable {
    let date: Date
    let title: String
    let body: String
}

extension NudgeScheduler {
    static func reminders(for timeline: [WidgetSnapshot], settings: AppSettings,
                          now: Date, calendar: Calendar = .current) -> [Reminder] {
        guard settings.remindersEnabled != false else { return [] }
        var reminders: [Reminder] = []
        for entry in timeline where !entry.isLearned {
            let dates = candidateDates(drop: entry.updatedAt, intensity: settings.nudgeIntensity, calendar: calendar)
            let next = nextDropDate(after: entry.updatedAt, hour: settings.dropHour, minute: settings.dropMinute,
                                    calendar: calendar)
            for date in dates where date > now && date < next {
                guard !isInQuietHours(date, quietHours: settings.quietHours, calendar: calendar) else { continue }
                let first = date == entry.updatedAt
                reminders.append(Reminder(date: date, title: first ? "Today’s word" : entry.word,
                                          body: first ? entry.word : entry.definition))
                if reminders.count == 60 { return reminders }
            }
        }
        return reminders
    }
}
