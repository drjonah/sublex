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
            let isolated = AppModel(words: words, store: .temporary())
            if DemoSeed.isActive {
                isolated.seedTwoWeeksOfDemoHistory()
                isolated.updateSettings { $0.appearance = DemoSeed.arguments.contains("-dark") ? .dark : .light }
                if let theme = DemoSeed.theme { isolated.updateSettings { $0.theme = theme } }
                if DemoSeed.arguments.contains("-ipa") { isolated.pronunciationStyle = .ipa }
            }
            _model = State(initialValue: isolated)
            return
        }
        #endif
        _model = State(initialValue: AppModel(
            words: words, store: .applicationFile("progress.json"), listsStore: .applicationFile("lists.json"),
            settingsStore: SettingsStore(), widgetStore: WidgetSnapshotStore(), reviewStore: .applicationFile("review.json"),
            notifications: manager, liveActivities: LiveActivityManager(), appIcon: AppIconManager(),
            sync: FeedSync(), cloudSync: CloudSyncEngine(), gameCenter: GameCenterManager()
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
