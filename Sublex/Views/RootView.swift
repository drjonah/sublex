import SwiftUI

enum AppTab { case today, archive }

struct RootView: View {
    @Bindable var model: AppModel
    let notifications: NotificationManager
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme
    @State private var tab: AppTab = DemoSeed.isActive && !DemoSeed.wantsToday ? .archive : .today
    @State private var showReview = DemoSeed.wantsReview

    /// The iPhone's own setting. An always dark theme overrides `colorScheme` and the scene's traits, but not the screen's.
    /// Read again whenever `scenePhase` or the theme changes.
    private var phoneIsDark: Bool {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        return (scene?.screen.traitCollection ?? .current).userInterfaceStyle == .dark
    }

    private var palette: Palette {
        let theme = model.settings.theme
        let systemIsDark = theme.isAlwaysDark ? phoneIsDark : colorScheme == .dark
        return theme.palette(dark: model.settings.appearance.isDark(system: systemIsDark))
    }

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
        .fullScreenCover(isPresented: $showReview) { ReviewView(model: model) }
        .themed(palette)
        .preferredColorScheme(model.settings.theme.colorScheme(for: model.settings.appearance))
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
            model.matchAppIcon()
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
