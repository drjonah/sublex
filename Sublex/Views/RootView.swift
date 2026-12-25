import SwiftUI

enum AppTab { case today, archive }

struct RootView: View {
    @Bindable var model: AppModel
    let notifications: NotificationManager
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab: AppTab = DemoSeed.isActive && !DemoSeed.wantsToday ? .archive : .today
    @State private var showReview = DemoSeed.wantsReview

    var body: some View {
        TabView(selection: $tab) {
            TodayView(model: model)
                .tabItem { Label("Today", systemImage: "book") }
                .tag(AppTab.today)
            NavigationStack {
                ArchiveView(model: model, notifications: notifications, showReview: $showReview)
            }
            .tabItem { Label("Archive", systemImage: "archivebox") }
            .tag(AppTab.archive)
        }
        .tint(SublexTheme.foreground)
        .preferredColorScheme(model.settings.appearance.colorScheme)
        .fullScreenCover(isPresented: $showReview) { ReviewView(model: model).tint(SublexTheme.foreground) }
        .alert("Couldn’t save changes", isPresented: $model.saveFailed) {
            Button("Retry") { model.retrySaving() }
            Button("Cancel", role: .cancel) {}
        }
        .onOpenURL { url in
            if url.scheme == "sublex", url.host == "today" { openToday() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .openToday)) { _ in openToday() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            model.refresh(calendarChanged: true)
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            model.refresh()
            model.authenticateGameCenter()
            await model.syncFeed()
            await model.syncCloudNow()
        }
        .task(id: scenePhase == .active ? model.nextDrop : nil) {
            guard scenePhase == .active else { return }
            let delay = max(0, model.nextDrop.timeIntervalSinceNow)
            do {
                try await Task.sleep(for: .seconds(delay + 0.1))
                if !Task.isCancelled { model.refresh() }
            } catch { return }
        }
    }

    private func openToday() {
        showReview = false
        tab = .today
    }
}
