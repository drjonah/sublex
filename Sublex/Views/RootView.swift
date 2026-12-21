import SwiftUI

struct RootView: View {
    @ObservedObject var model: AppModel
    @AppStorage(AppearanceMode.storageKey) private var appearance = AppearanceMode.system.rawValue
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TodayView(model: model)
            .preferredColorScheme(AppearanceMode(rawValue: appearance)?.colorScheme)
            .task { await model.syncFeed() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { model.refresh() }
            }
    }
}
