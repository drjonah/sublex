import ActivityKit
import Foundation
import UIKit

enum PinChange {
    /// Refreshes a pinned word and clears old ones. Never pins a word by itself.
    case none
    case pin, unpin
}

struct LiveActivityRequest: Equatable {
    var pinningAllowed: Bool
    var change = PinChange.none
    var word: Word?
    var isLearned: Bool
    var date: Date
    var nextDrop: Date
    var theme = ColorTheme.mono

    /// What a pinned word shows, or `nil` if nothing may stay pinned. A word stays after it is learned.
    func content(activitiesEnabled: Bool, calendar: Calendar = .current) -> SublexWordAttributes.ContentState? {
        guard pinningAllowed, activitiesEnabled, change != .unpin, let word else { return nil }
        return .make(word: word, isLearned: isLearned, date: date, theme: theme, calendar: calendar)
    }
}

@MainActor
protocol LiveActivitySyncing: AnyObject {
    var areActivitiesEnabled: Bool { get }
    func sync(_ request: LiveActivityRequest)
    /// Reports the civil days now on the Lock Screen, at once if there are any and again on every change.
    func observeShownDays(_ onChange: @escaping @MainActor (Set<String>) -> Void)
}

@MainActor
final class LiveActivityManager: LiveActivitySyncing {
    private typealias WordActivity = Activity<SublexWordAttributes>
    private var pending: Task<Void, Never>?
    private var shownDays: [String: String] = [:]
    private var watchedIDs = Set<String>()
    private var shownDaysChanged: (@MainActor (Set<String>) -> Void)?

    var areActivitiesEnabled: Bool {
        ActivityAuthorizationInfo().areActivitiesEnabled
    }

    // Requests run in order and are never dropped, so a refresh cannot undo a tap on the pin.
    func sync(_ request: LiveActivityRequest) {
        let previous = pending
        pending = Task { [weak self] in
            await previous?.value
            await self?.reconcile(request)
        }
    }

    func observeShownDays(_ onChange: @escaping @MainActor (Set<String>) -> Void) {
        shownDaysChanged = onChange
        for activity in WordActivity.activities { watch(activity) }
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

    private func reconcile(_ request: LiveActivityRequest) async {
        let state = request.content(activitiesEnabled: areActivitiesEnabled)
        let day = Calendar.current.civilDateString(for: request.date)
        let current = state == nil ? nil : WordActivity.activities.first {
            $0.attributes.dayID == day && ($0.activityState == .active || $0.activityState == .stale)
        }
        for other in WordActivity.activities where other.id != current?.id {
            await other.end(nil, dismissalPolicy: .immediate)
            record(.ended, of: other)
        }
        guard let state else { return }
        let content = ActivityContent(state: state, staleDate: request.nextDrop)
        if let current {
            if current.content.state != state || current.content.staleDate != request.nextDrop {
                await current.update(content)
            }
        } else if request.change == .pin, UIApplication.shared.applicationState == .active, Date() < request.nextDrop,
                  let activity = try? WordActivity.request(attributes: SublexWordAttributes(dayID: day), content: content) {
            watch(activity)
        }
    }
}
