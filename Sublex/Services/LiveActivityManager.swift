import ActivityKit
import Foundation
import UIKit
import UserNotifications

struct LiveActivityRequest: Equatable {
    var preferenceEnabled: Bool
    var word: Word?
    var isLearned: Bool
    var date: Date
    var nextDrop: Date
    var upcomingWord: Word?
    var followingDrop: Date

    /// What to show now, or `nil` to end today's activity. A pinned word stays after it is learned.
    func content(activitiesEnabled: Bool, calendar: Calendar = .current) -> SublexWordAttributes.ContentState? {
        guard preferenceEnabled, activitiesEnabled, let word else { return nil }
        return .make(word: word, isLearned: isLearned, date: date, calendar: calendar)
    }
}

@MainActor
protocol LiveActivitySyncing: AnyObject {
    var areActivitiesEnabled: Bool { get }
    func sync(_ request: LiveActivityRequest, pin: Bool, onScheduled: @escaping @MainActor (Date?) -> Void)
    /// Reports the civil days now on the Lock Screen, at once if there are any and again on every change.
    func observeShownDays(_ onChange: @escaping @MainActor (Set<String>) -> Void)
}

@MainActor
final class LiveActivityManager: LiveActivitySyncing {
    private typealias WordActivity = Activity<SublexWordAttributes>
    private var pending: Task<Void, Never>?
    private let lastStartedKey = "liveActivity.lastStartedDay"
    private let scheduledKey = "liveActivity.scheduledDay"
    private var shownDays: [String: String] = [:]
    private var watchedIDs = Set<String>()
    private var shownDaysChanged: (@MainActor (Set<String>) -> Void)?

    var areActivitiesEnabled: Bool {
        ActivityAuthorizationInfo().areActivitiesEnabled
    }

    // Wait for any in-flight end/update before inspecting ActivityKit again.
    func sync(_ request: LiveActivityRequest, pin: Bool, onScheduled: @escaping @MainActor (Date?) -> Void) {
        let previous = pending
        previous?.cancel()
        pending = Task { [weak self] in
            await previous?.value
            guard let self, !Task.isCancelled else { return }
            let scheduled = await reconcile(request, pin: pin)
            if !Task.isCancelled { onScheduled(scheduled) }
        }
    }

    func observeShownDays(_ onChange: @escaping @MainActor (Set<String>) -> Void) {
        shownDaysChanged = onChange
        for activity in WordActivity.activities { watch(activity) }
        // Scheduled activities can start while the app is suspended.
        Task { [weak self] in
            for await activity in WordActivity.activityUpdates { self?.watch(activity) }
        }
    }

    /// Follows one activity until it ends, including when the user swipes it away.
    private func watch(_ activity: WordActivity) {
        guard watchedIDs.insert(activity.id).inserted else { return }
        record(activity.activityState, of: activity)
        Task { [weak self] in
            for await state in activity.activityStateUpdates { self?.record(state, of: activity) }
        }
    }

    private func record(_ state: ActivityState, of activity: WordActivity) {
        let day = state == .active || state == .stale ? activity.attributes.dayID : nil
        guard shownDays[activity.id] != day else { return }
        shownDays[activity.id] = day
        shownDaysChanged?(Set(shownDays.values))
    }

    private func reconcile(_ request: LiveActivityRequest, pin: Bool) async -> Date? {
        if let state = request.content(activitiesEnabled: areActivitiesEnabled) {
            await present(state, request: request, pin: pin)
            // An unlearned word keeps its place until the app opens after the next drop.
            guard request.isLearned, !Task.isCancelled else { return nil }
        }
        if #available(iOS 26.0, *), request.preferenceEnabled, areActivitiesEnabled,
           let upcoming = request.upcomingWord, request.nextDrop > Date() {
            return await schedule(upcoming, request: request)
        }
        await endActivities { !self.isToday($0, request) }
        return nil
    }

    private func present(_ state: SublexWordAttributes.ContentState, request: LiveActivityRequest, pin: Bool) async {
        let day = Calendar.current.civilDateString(for: request.date)
        let current = WordActivity.activities.first { isToday($0, request) }
        await endActivities { $0.id != current?.id && !(request.isLearned && self.isPending($0)) }
        guard !Task.isCancelled else { return }
        let content = makeContent(state, until: request.nextDrop)
        if let current {
            UserDefaults.standard.set(day, forKey: lastStartedKey)
            if current.content.state != state || current.content.staleDate != request.nextDrop {
                await current.update(content)
            }
            return
        }
        // Respect a dismissal or the system's time limit until the user pins again.
        let started = [lastStartedKey, scheduledKey].contains { UserDefaults.standard.string(forKey: $0) == day }
        guard pin || !started,
              UIApplication.shared.applicationState == .active, Date() < request.nextDrop else { return }
        let attributes = SublexWordAttributes(dayID: day)
        if let activity = try? WordActivity.request(attributes: attributes, content: content) {
            UserDefaults.standard.set(day, forKey: lastStartedKey)
            watch(activity)
        }
    }

    @available(iOS 26.0, *)
    private func schedule(_ word: Word, request: LiveActivityRequest) async -> Date? {
        let start = request.nextDrop
        let state = SublexWordAttributes.ContentState.make(word: word, isLearned: false, date: start)
        let existing = WordActivity.activities.first {
            $0.activityState == .pending && $0.attributes.scheduledStart == start && $0.content.state == state
        }
        await endActivities { $0.id != existing?.id && !self.isToday($0, request) }
        let authorization = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        guard !Task.isCancelled else { return nil }
        guard authorization == .authorized else {
            await endActivities { !self.isToday($0, request) }
            return nil
        }
        if existing != nil { return start }
        guard !Task.isCancelled, UIApplication.shared.applicationState == .active, start > Date() else { return nil }
        let day = Calendar.current.civilDateString(for: start)
        let attributes = SublexWordAttributes(dayID: day, scheduledStart: start)
        let content = makeContent(state, until: request.followingDrop)
        let alert = AlertConfiguration(title: "Today’s word", body: "\(state.word)", sound: .default)
        do {
            _ = try WordActivity.request(attributes: attributes, content: content, pushType: nil,
                                         style: .standard, alertConfiguration: alert, start: start)
            UserDefaults.standard.set(day, forKey: scheduledKey)
            return start
        } catch {
            // Leave the regular local notification in place if scheduling fails.
            return nil
        }
    }

    /// Ranks later words higher, so a new word sits above the previous one until the app opens and ends it.
    private func makeContent(_ state: SublexWordAttributes.ContentState,
                             until end: Date) -> ActivityContent<SublexWordAttributes.ContentState> {
        ActivityContent(state: state, staleDate: end, relevanceScore: end.timeIntervalSinceReferenceDate)
    }

    /// Whether an activity is showing the requested word's day, if that word should be shown at all.
    private func isToday(_ activity: WordActivity, _ request: LiveActivityRequest) -> Bool {
        request.content(activitiesEnabled: areActivitiesEnabled) != nil &&
            activity.attributes.dayID == Calendar.current.civilDateString(for: request.date) &&
            (activity.activityState == .active || activity.activityState == .stale)
    }

    private func isPending(_ activity: WordActivity) -> Bool {
        if #available(iOS 26.0, *) { return activity.activityState == .pending }
        return false
    }

    private func endActivities(where shouldEnd: (WordActivity) -> Bool) async {
        for other in WordActivity.activities.filter(shouldEnd) {
            guard !Task.isCancelled else { return }
            if isPending(other), UserDefaults.standard.string(forKey: scheduledKey) == other.attributes.dayID {
                UserDefaults.standard.removeObject(forKey: scheduledKey)
            }
            await other.end(nil, dismissalPolicy: .immediate)
            record(.ended, of: other)
        }
    }
}
