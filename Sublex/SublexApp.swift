import SwiftUI

@main
struct SublexApp: App {
    @StateObject private var model: AppModel

    init() {
        let words = WordFeed.bundled()
        let progress = ProgressStore.default
        let lists = ListsStore.default
        let settings = SettingsStore.default
        DemoSeed.prepareIfNeeded(words: words, progress: progress, lists: lists, settings: settings)
        _model = StateObject(wrappedValue: AppModel(
            words: words,
            store: progress,
            listsStore: lists,
            settingsStore: settings,
            sync: FeedSync()
        ))
    }

    var body: some Scene {
        WindowGroup { RootView(model: model) }
    }
}
