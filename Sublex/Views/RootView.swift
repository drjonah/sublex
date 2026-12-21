import SwiftUI

enum AppTab: String {
    case today, archive
}

struct RootView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var notifications: NotificationManager
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab: AppTab = DemoSeed.wantsArchive || DemoSeed.wantsSettings ? .archive : .today
    @State private var showSettings = DemoSeed.wantsSettings

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch tab {
                case .today:
                    TodayView(model: model)
                case .archive:
                    NavigationStack {
                        ArchiveView(model: model, showSettings: $showSettings)
                            .navigationDestination(isPresented: $showSettings) {
                                SettingsView(model: model, notifications: notifications)
                            }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            if !showSettings || tab != .archive {
                tabBar
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .preferredColorScheme(model.settings.appearance.colorScheme)
        .task {
            await notifications.refreshStatus()
            if notifications.authorizationStatus == .notDetermined {
                await notifications.requestAuthorization()
            }
            model.syncNotifications()
            await model.syncFeed()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                model.refresh()
                Task { await notifications.refreshStatus() }
            }
        }
        .onChange(of: tab) { _, _ in
            if tab != .archive { showSettings = false }
        }
    }

    private var tabBar: some View {
        HStack {
            tabButton(.today, title: "Today")
            tabButton(.archive, title: "Archive")
        }
        .padding(.top, 10)
        .padding(.bottom, 6)
        .background(Theme.background)
        .overlay(alignment: .top) {
            Rectangle().fill(Theme.secondary.opacity(0.18)).frame(height: 0.5)
        }
    }

    private func tabButton(_ value: AppTab, title: String) -> some View {
        Button {
            tab = value
        } label: {
            Text(title)
                .font(Theme.sans(16))
                .fontWeight(tab == value ? .semibold : .regular)
                .foregroundStyle(tab == value ? Theme.foreground : Theme.secondary)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(tab == value ? .isSelected : [])
    }
}
