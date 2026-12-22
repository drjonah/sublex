import SwiftUI

@main
struct SublexApp: App {
    @StateObject private var model: AppModel
    @StateObject private var notifications: NotificationManager
    @StateObject private var speech = PronunciationService()

    init() {
        let words = WordFeed.bundled()
        let progress = ProgressStore.default
        let lists = ListsStore.default
        let settings = SettingsStore.default
        let reviews = ReviewStore.default
        DemoSeed.prepareIfNeeded(words: words, progress: progress, lists: lists, settings: settings, reviews: reviews)
        let manager = NotificationManager()
        _notifications = StateObject(wrappedValue: manager)
        _model = StateObject(wrappedValue: AppModel(
            words: words,
            store: progress,
            listsStore: lists,
            settingsStore: settings,
            widgetStore: .shared,
            reviewStore: reviews,
            notifications: manager,
            sync: FeedSync()
        ))
    }

    var body: some Scene {
        WindowGroup {
            RootView(model: model, notifications: notifications)
                .environmentObject(speech)
        }
    }
}
