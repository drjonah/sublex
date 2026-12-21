import SwiftUI

@main
struct SublexApp: App {
    @StateObject private var model: AppModel
    @StateObject private var notifications: NotificationManager

    init() {
        let words = WordFeed.bundled()
        let progress = ProgressStore.default
        let lists = ListsStore.default
        let settings = SettingsStore.default
        DemoSeed.prepareIfNeeded(words: words, progress: progress, lists: lists, settings: settings)
        let manager = NotificationManager()
        _notifications = StateObject(wrappedValue: manager)
        _model = StateObject(wrappedValue: AppModel(
            words: words,
            store: progress,
            listsStore: lists,
            settingsStore: settings,
            widgetStore: .shared,
            notifications: manager,
            sync: FeedSync()
        ))
    }

    var body: some Scene {
        WindowGroup { RootView(model: model, notifications: notifications) }
    }
}
