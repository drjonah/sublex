import Foundation
import UserNotifications

@MainActor
final class NotificationManager: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    @Published private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined
    private let center: UNUserNotificationCenter
    private var pending: Task<Void, Never>?
    private var scheduled: [Reminder]?
    private let prefix = "nudge."

    init(center: UNUserNotificationCenter = .current()) {
        self.center = center
        super.init()
        center.delegate = self
    }

    var isAuthorized: Bool {
        [.authorized, .provisional, .ephemeral].contains(authorizationStatus)
    }

    func refreshStatus() async {
        let status = await center.notificationSettings().authorizationStatus
        if status != authorizationStatus {
            authorizationStatus = status
            scheduled = nil
        }
    }

    func requestAuthorization() async {
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
        await refreshStatus()
    }

    // Serialize updates, including any add already in flight. A superseded plan
    // cannot reintroduce a reminder after the word has been learned.
    func reschedule(timeline: [WidgetSnapshot], settings: AppSettings, now: Date, excluding activityDrop: Date? = nil) {
        let previous = pending
        previous?.cancel()
        pending = Task { [weak self] in
            await previous?.value
            guard let self, !Task.isCancelled else { return }
            await refreshStatus()
            guard !Task.isCancelled else { return }
            let reminders = isAuthorized ? NudgeScheduler.reminders(for: timeline, settings: settings, now: now) : []
            let desired = reminders.filter { $0.date != activityDrop }
            guard desired != scheduled else { return }
            let existing = await center.pendingNotificationRequests()
            guard !Task.isCancelled else { return }
            scheduled = nil
            let requests = desired.map(makeRequest)
            let ids = Set(requests.map(\.identifier))
            let stale = existing.map(\.identifier).filter { $0.hasPrefix(self.prefix) && !ids.contains($0) }
            if !stale.isEmpty { center.removePendingNotificationRequests(withIdentifiers: stale) }
            let current = Dictionary(uniqueKeysWithValues: existing.map { ($0.identifier, $0) })
            for request in requests {
                guard !Task.isCancelled else { return }
                if let old = current[request.identifier], old.content == request.content,
                   old.trigger == request.trigger { continue }
                do { try await center.add(request) } catch { return }
            }
            scheduled = desired
        }
    }

    private func makeRequest(_ reminder: Reminder) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = reminder.title
        content.body = reminder.body
        content.sound = .default
        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        return UNNotificationRequest(identifier: prefix + String(Int(reminder.date.timeIntervalSince1970)),
                                     content: content, trigger: trigger)
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        await MainActor.run { NotificationCenter.default.post(name: .openToday, object: nil) }
    }
}

extension Notification.Name {
    static let openToday = Notification.Name("app.sublex.openToday")
}
