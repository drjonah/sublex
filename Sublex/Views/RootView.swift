import SwiftUI

enum AppTab: String {
    case today, archive
}

struct RootView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var notifications: NotificationManager
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab: AppTab = (DemoSeed.wantsArchive || DemoSeed.wantsArchiveSearch || DemoSeed.wantsSettings || DemoSeed.wantsReview) ? .archive : .today
    @State private var showSettings = DemoSeed.wantsSettings
    @State private var showReview = DemoSeed.wantsReview
    @State private var searchActive = DemoSeed.wantsArchiveSearch
    @State private var query = DemoSeed.wantsArchiveSearch ? "Dec" : ""
    @State private var filter: HistoryFilter = .all
    @State private var archiveScrollToken = 0
    @FocusState private var searchFocused: Bool

    private var showsChrome: Bool {
        !showSettings && !showReview
    }

    var body: some View {
        Group {
            switch tab {
            case .today:
                TodayView(model: model)
            case .archive:
                NavigationStack {
                    ArchiveView(
                        model: model,
                        showSettings: $showSettings,
                        showReview: $showReview,
                        query: $query,
                        filter: $filter,
                        searchActive: searchActive,
                        scrollToTopToken: archiveScrollToken
                    )
                    .navigationDestination(isPresented: $showSettings) {
                        SettingsView(model: model, notifications: notifications)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SublexTheme.background.ignoresSafeArea())
        .overlay(alignment: .bottom) {
            if showsChrome {
                BottomChrome(
                    tab: $tab,
                    searchActive: $searchActive,
                    query: $query,
                    filter: $filter,
                    onArchiveReselect: { archiveScrollToken += 1 },
                    searchFocused: $searchFocused
                )
            }
        }
        .preferredColorScheme(model.settings.appearance.colorScheme)
        .fullScreenCover(isPresented: $showReview) {
            ReviewView(model: model)
        }
        .task {
            await notifications.refreshStatus()
            if !DemoSeed.isActive, notifications.authorizationStatus == .notDetermined {
                await notifications.requestAuthorization()
            }
            model.syncNotifications()
            if !DemoSeed.isActive {
                await model.syncFeed()
            }
            if DemoSeed.wantsArchiveSearch {
                searchFocused = false
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                model.refresh()
                Task { await notifications.refreshStatus() }
            }
        }
        .onChange(of: tab) { _, newTab in
            if newTab != .archive {
                showSettings = false
                searchActive = false
                searchFocused = false
            }
        }
    }
}
