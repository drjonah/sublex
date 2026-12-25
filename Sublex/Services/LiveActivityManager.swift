import ActivityKit
import Foundation
import UIKit
import UserNotifications

struct LiveActivityRequest: Equatable {
    var preferenceEnabled: Bool
    var word: Word?
    var isLearned: Bool
    /// The user pinned this word after learning it.
    var keepsLearned = false
    var date: Date
    var nextDrop: Date
    var upcomingWord: Word?
    var followingDrop: Date

    /// What to show now, or `nil` to end today's activity.
    func content(activitiesEnabled: Bool, calendar: Calendar = .current) -> SublexWordAttributes.ContentState? {
        guard preferenceEnabled, activitiesEnabled, let word, !isLearned || keepsLearned else { return nil }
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
            return nil
        }
        if #available(iOS 26.0, *), request.preferenceEnabled, areActivitiesEnabled,
           let upcoming = request.upcomingWord, request.nextDrop > Date() {
            return await schedule(upcoming, request: request)
        }
        await endOthers(keeping: nil)
        return nil
    }

    private func present(_ state: SublexWordAttributes.ContentState, request: LiveActivityRequest, pin: Bool) async {
        let day = Calendar.current.civilDateString(for: request.date)
        let current = WordActivity.activities.first {
            $0.attributes.dayID == day && ($0.activityState == .active || $0.activityState == .stale)
        }
        await endOthers(keeping: current)
        guard !Task.isCancelled else { return }
        let content = ActivityContent(state: state, staleDate: request.nextDrop)
        if let current {
            UserDefaults.standard.set(day, forKey: lastStartedKey)
            if current.content.state != state || current.content.staleDate != request.nextDrop {
                await current.update(content)
            }
            return
        }
        // Respect a dismissal or the system's time limit until the user pins again.
        guard pin || UserDefaults.standard.string(forKey: lastStartedKey) != day,
              UIApplication.shared.applicationState == .active, Date() < request.nextDrop else { return }
        let attributes = SublexWordAttributes(dayID: day)
        if let started = try? WordActivity.request(attributes: attributes, content: content) {
            UserDefaults.standard.set(day, forKey: lastStartedKey)
            watch(started)
        }
    }

    @available(iOS 26.0, *)
    private func schedule(_ word: Word, request: LiveActivityRequest) async -> Date? {
        let start = request.nextDrop
        let state = SublexWordAttributes.ContentState.make(word: word, isLearned: false, date: start)
        let existing = WordActivity.activities.first {
            $0.activityState == .pending && $0.attributes.scheduledStart == start && $0.content.state == state
        }
        await endOthers(keeping: existing)
        let authorization = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        guard !Task.isCancelled else { return nil }
        guard authorization == .authorized else {
            await endOthers(keeping: nil)
            return nil
        }
        if existing != nil { return start }
        guard !Task.isCancelled, UIApplication.shared.applicationState == .active, start > Date() else { return nil }
        let day = Calendar.current.civilDateString(for: start)
        let attributes = SublexWordAttributes(dayID: day, scheduledStart: start)
        let content = ActivityContent(state: state, staleDate: request.followingDrop)
        let alert = AlertConfiguration(title: "Today’s word", body: "\(state.word)", sound: .default)
        do {
            _ = try WordActivity.request(attributes: attributes, content: content, pushType: nil,
                                         style: .standard, alertConfiguration: alert, start: start)
            UserDefaults.standard.set(day, forKey: lastStartedKey)
            return start
        } catch {
            // Leave the regular local notification in place if scheduling fails.
            return nil
        }
    }

    private func endOthers(keeping activity: WordActivity?) async {
        for other in WordActivity.activities where other.id != activity?.id {
            guard !Task.isCancelled else { return }
            if #available(iOS 26.0, *), other.activityState == .pending,
               UserDefaults.standard.string(forKey: lastStartedKey) == other.attributes.dayID {
                UserDefaults.standard.removeObject(forKey: lastStartedKey)
            }
            await other.end(nil, dismissalPolicy: .immediate)
            record(.ended, of: other)
        }
    }
}
