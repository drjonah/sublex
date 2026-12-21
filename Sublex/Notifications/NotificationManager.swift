import Foundation
import UserNotifications

@MainActor
final class NotificationManager: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let nudgePrefix = "nudge."
    static let testIdentifier = "nudge.test"

    @Published private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined

    private let center: UNUserNotificationCenter
    private let calendar: Calendar

    init(center: UNUserNotificationCenter = .current(), calendar: Calendar = .current) {
        self.center = center
        self.calendar = calendar
        super.init()
        center.delegate = self
    }

    var statusLabel: String {
        switch authorizationStatus {
        case .authorized, .provisional, .ephemeral: return "On"
        case .denied: return "Off"
        case .notDetermined: return "Not enabled"
        @unknown default: return "Unknown"
        }
    }

    var isAuthorized: Bool {
        switch authorizationStatus {
        case .authorized, .provisional, .ephemeral: return true
        default: return false
        }
    }

    func refreshStatus() async {
        let settings = await center.notificationSettings()
        authorizationStatus = settings.authorizationStatus
    }

    @discardableResult
    func requestAuthorization() async -> Bool {
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            await refreshStatus()
            return granted
        } catch {
            await refreshStatus()
            return false
        }
    }

    func reschedule(word: Word?, isLearned: Bool, settings: AppSettings, now: Date = Date()) {
        Task { await rescheduleNow(word: word, isLearned: isLearned, settings: settings, now: now) }
    }

    func cancelToday() {
        Task { await cancelPendingNudges() }
    }

    func sendTestNudge(word: Word?) {
        Task { await sendTestNudgeNow(word: word) }
    }

    func rescheduleNow(word: Word?, isLearned: Bool, settings: AppSettings, now: Date = Date()) async {
        await refreshStatus()
        await cancelPendingNudges()
        guard isAuthorized, let word, !isLearned else {
            if isAuthorized, isLearned {
                await scheduleNextDropIfNeeded(word: word, settings: settings, now: now, learnedToday: true)
            }
            return
        }

        let quiet = QuietHours(
            startHour: settings.quietStartHour,
            startMinute: settings.quietStartMinute,
            endHour: settings.quietEndHour,
            endMinute: settings.quietEndMinute
        )
        let triggers = NudgeScheduler.triggers(
            now: now,
            dropHour: settings.dropHour,
            dropMinute: settings.dropMinute,
            intensity: settings.nudgeIntensity,
            quietHours: quiet,
            isLearnedToday: false,
            calendar: calendar
        )
        for trigger in triggers {
            await add(word: word, at: trigger.date, isDrop: trigger.isDrop)
        }
        if triggers.isEmpty {
            await scheduleNextDropIfNeeded(word: word, settings: settings, now: now, learnedToday: false)
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }

    private func scheduleNextDropIfNeeded(word: Word?, settings: AppSettings, now: Date, learnedToday: Bool) async {
        guard let word else { return }
        let next = NudgeScheduler.nextDropDate(
            after: now,
            hour: settings.dropHour,
            minute: settings.dropMinute,
            calendar: calendar
        )
        let quiet = QuietHours(
            startHour: settings.quietStartHour,
            startMinute: settings.quietStartMinute,
            endHour: settings.quietEndHour,
            endMinute: settings.quietEndMinute
        )
        guard next > now, !NudgeScheduler.isInQuietHours(next, quietHours: quiet, calendar: calendar) else { return }
        if learnedToday || !calendar.isDate(next, inSameDayAs: now) {
            await add(word: word, at: next, isDrop: true, identifierSuffix: "nextdrop")
        }
    }

    private func cancelPendingNudges() async {
        let pending = await center.pendingNotificationRequests()
        let ids = pending.map(\.identifier).filter { $0.hasPrefix(Self.nudgePrefix) && $0 != Self.testIdentifier }
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }

    private func add(word: Word, at date: Date, isDrop: Bool, identifierSuffix: String? = nil) async {
        let content = UNMutableNotificationContent()
        content.title = isDrop ? "Today's word" : word.word
        content.body = isDrop
            ? "Still waiting on today's word: \(word.word) — tap to mark it learned."
            : "\(word.word): \(word.definition)"
        content.sound = .default

        let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let stamp = identifierSuffix ?? String(format: "%02d%02d", comps.hour ?? 0, comps.minute ?? 0)
        let day = String(format: "%04d-%02d-%02d", comps.year ?? 0, comps.month ?? 0, comps.day ?? 0)
        let request = UNNotificationRequest(
            identifier: "\(Self.nudgePrefix)\(day).\(stamp)",
            content: content,
            trigger: trigger
        )
        try? await center.add(request)
    }

    private func sendTestNudgeNow(word: Word?) async {
        if !isAuthorized {
            _ = await requestAuthorization()
        }
        guard isAuthorized else { return }

        let content = UNMutableNotificationContent()
        let name = word?.word ?? "laconic"
        content.title = "Today's word"
        content.body = "Still waiting on today's word: \(name) — tap to mark it learned."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
        let request = UNNotificationRequest(identifier: Self.testIdentifier, content: content, trigger: trigger)
        center.removePendingNotificationRequests(withIdentifiers: [Self.testIdentifier])
        try? await center.add(request)
    }
}
