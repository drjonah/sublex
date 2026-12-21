import Foundation

struct QuietHours: Equatable {
    var startHour: Int
    var startMinute: Int
    var endHour: Int
    var endMinute: Int

    static let `default` = QuietHours(startHour: 22, startMinute: 0, endHour: 7, endMinute: 0)

    var startMinutes: Int { startHour * 60 + startMinute }
    var endMinutes: Int { endHour * 60 + endMinute }
}

struct NudgeTrigger: Equatable {
    var date: Date
    var isDrop: Bool
}

/// Pure, deterministic schedule of today's remaining local notifications.
enum NudgeScheduler {
    static let normalOffsets: [TimeInterval] = [0, 3 * 3600, 7 * 3600]
    static let relentlessInterval: TimeInterval = 2 * 3600

    static func triggers(
        now: Date,
        dropHour: Int,
        dropMinute: Int,
        intensity: NudgeIntensity,
        quietHours: QuietHours,
        isLearnedToday: Bool,
        calendar: Calendar = .current
    ) -> [NudgeTrigger] {
        guard !isLearnedToday else { return [] }

        let drop = dropDate(on: now, hour: dropHour, minute: dropMinute, calendar: calendar)
        return candidateDates(drop: drop, intensity: intensity, calendar: calendar)
            .filter { $0 > now }
            .filter { calendar.isDate($0, inSameDayAs: now) }
            .filter { !isInQuietHours($0, quietHours: quietHours, calendar: calendar) }
            .map { NudgeTrigger(date: $0, isDrop: $0 == drop) }
    }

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
