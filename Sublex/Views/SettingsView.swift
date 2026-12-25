import SwiftUI

struct SettingsView: View {
    @Bindable var model: AppModel
    @ObservedObject var notifications: NotificationManager
    @Environment(\.openURL) private var openURL
    @State private var requesting = false
    @State private var showAchievements = false

    private var remindersOn: Bool {
        notifications.isAuthorized && model.settings.remindersEnabled != false
    }

    var body: some View {
        Form {
            Section("Daily word") {
                DatePicker("Daily time", selection: Binding(get: { model.settings.dropTimeDate },
                                                            set: model.setDropTime), displayedComponents: .hourAndMinute)
            }
            Section("Reminders") {
                if notifications.authorizationStatus == .denied {
                    Button("Allow notifications in Settings") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                    }
                } else {
                    Toggle("Notifications", isOn: Binding(get: { remindersOn }, set: toggleNotifications))
                        .disabled(requesting)
                }
                if remindersOn {
                    Picker("Frequency", selection: Binding(get: { model.settings.nudgeIntensity },
                                                           set: model.setNudgeIntensity)) {
                        ForEach(NudgeIntensity.allCases) { Text($0.title).tag($0) }
                    }
                    NavigationLink {
                        QuietHoursView(model: model)
                    } label: {
                        LabeledContent("Quiet hours", value: quietLabel)
                    }
                }
            }
            Section {
                Toggle("Dynamic Island", isOn: Binding(
                    get: { model.isDynamicIslandEnabled },
                    set: model.setDynamicIslandEnabled
                ))
                if model.isDynamicIslandEnabled && !model.areLiveActivitiesEnabled {
                    Text("Allow Live Activities for Sublex in iOS Settings.")
                } else if model.isDynamicIslandEnabled, model.today != nil, !model.isLearned {
                    Button("Pin today's word to Dynamic Island") {
                        model.pinTodayToDynamicIsland()
                    }
                }
            } header: {
                Text("Live Activities")
            } footer: {
                Text("Shows the word on the Lock Screen and, where available, the Dynamic Island for up to eight hours or until learned.")
            }
            Section {
                Toggle("Game Center", isOn: Binding(
                    get: { model.isGameCenterEnabled },
                    set: model.setGameCenterEnabled
                ))
                if model.isGameCenterEnabled {
                    if model.isGameCenterAuthenticated {
                        Button("Achievements") { showAchievements = true }
                    } else {
                        LabeledContent("Achievements", value: "Signed out")
                            .foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("Achievements")
            } footer: {
                Text("Reports streaks, learned words, and a perfect five-card review. Turn Game Center off to hide banners.")
            }
            Section {
                LabeledContent("iCloud Sync", value: model.cloudSyncStatus.label)
                Button("Sync now") {
                    Task { await model.syncCloudNow() }
                }
                .disabled(model.cloudSyncStatus == .syncing)
            } footer: {
                Text("Streaks, history, and lists stay in your private iCloud database. No Sublex account is required.")
            }
            Section {
                Picker("Theme", selection: Binding(get: { model.settings.appearance }, set: model.setAppearance)) {
                    ForEach(AppearanceMode.allCases) { Text($0.rawValue.capitalized).tag($0) }
                }
                Picker("Pronunciation", selection: $model.pronunciationStyle) {
                    Text("Simple").tag(PronunciationStyle.simple)
                    Text("IPA").tag(PronunciationStyle.ipa)
                }
                Toggle("Show definition on widget", isOn: Binding(
                    get: { model.settings.widgetDisplay == .wordAndDefinition },
                    set: { model.setWidgetDisplay($0 ? .wordAndDefinition : .wordOnly) }
                ))
            } header: {
                Text("Appearance")
            }
            Section {
                Link("Privacy Policy", destination: URL(string: "https://drjonah.github.io/sublex/privacy.html")!)
                Link("GitHub", destination: URL(string: "https://github.com/drjonah/sublex")!)
            } header: {
                Text("About")
            } footer: {
                Text(AppVersion.label()).frame(maxWidth: .infinity).padding(.top, 20)
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .task {
            await notifications.refreshStatus()
            model.authenticateGameCenter()
        }
        .sheet(isPresented: $showAchievements) {
            GameCenterAchievementsSheet()
        }
    }

    private var quietLabel: String {
        let start = model.settings.quietStartDate
        let end = model.settings.quietEndDate
        if start == end { return "Off" }
        return "\(start.formatted(date: .omitted, time: .shortened)) – \(end.formatted(date: .omitted, time: .shortened))"
    }

    private func toggleNotifications(_ enabled: Bool) {
        if enabled && !notifications.isAuthorized {
            requesting = true
            Task {
                await notifications.requestAuthorization()
                requesting = false
                if notifications.isAuthorized { model.updateSettings { $0.remindersEnabled = true } }
            }
        } else {
            model.updateSettings { $0.remindersEnabled = enabled }
        }
    }
}

private struct QuietHoursView: View {
    let model: AppModel
    var body: some View {
        Form {
            Section {
                DatePicker("From", selection: Binding(get: { model.settings.quietStartDate },
                                                      set: { model.setQuietHours(start: $0, end: model.settings.quietEndDate) }),
                           displayedComponents: .hourAndMinute)
                DatePicker("Until", selection: Binding(get: { model.settings.quietEndDate },
                                                       set: { model.setQuietHours(start: model.settings.quietStartDate, end: $0) }),
                           displayedComponents: .hourAndMinute)
            } footer: {
                Text("Reminders are silent during these hours. Set both times to the same value to turn quiet hours off.")
            }
        }
        .navigationTitle("Quiet hours")
        .navigationBarTitleDisplayMode(.inline)
    }
}
