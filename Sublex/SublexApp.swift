import SwiftUI

@main
struct SublexApp: App {
    @State private var model: AppModel
    private let notifications: NotificationManager

    init() {
        let words = WordFeed.bundled()
        let manager = NotificationManager()
        notifications = manager
        #if DEBUG
        if DemoSeed.isActive || ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            let progress = ProgressStore(fileURL: URL.temporaryDirectory.appendingPathComponent(UUID().uuidString))
            let isolated = AppModel(words: words, store: progress)
            if DemoSeed.isActive {
                isolated.seedTwoWeeksOfDemoHistory()
                isolated.setAppearance(DemoSeed.arguments.contains("-dark") ? .dark : .light)
                if DemoSeed.arguments.contains("-ipa") { isolated.pronunciationStyle = .ipa }
            }
            _model = State(initialValue: isolated)
            return
        }
        #endif
        _model = State(initialValue: AppModel(
            words: words, store: .default, listsStore: .default, settingsStore: .default,
            widgetStore: .shared, reviewStore: .default,
            notifications: manager, liveActivities: LiveActivityManager(), sync: FeedSync(), cloudSync: CloudSyncEngine(),
            gameCenter: GameCenterManager()
        ))
    }

    var body: some Scene {
        WindowGroup {
            if model.loadFailed {
                ContentUnavailableView("Couldn’t load Sublex", systemImage: "externaldrive.badge.exclamationmark",
                                       description: Text("Your saved files are untouched. Close and reopen the app to try again."))
            } else {
                RootView(model: model, notifications: notifications)
            }
        }
    }
}
