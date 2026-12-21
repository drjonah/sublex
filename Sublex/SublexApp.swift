import SwiftUI

@main
struct SublexApp: App {
    @StateObject private var model = AppModel(
        words: WordFeed.bundled(),
        store: .default,
        sync: FeedSync()
    )

    var body: some Scene {
        WindowGroup { RootView(model: model) }
    }
}
