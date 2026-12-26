import SwiftUI

struct SettingsView: View {
    @Bindable var model: AppModel
    @ObservedObject var notifications: NotificationManager
    @Environment(\.openURL) private var openURL
    @Environment(\.palette) private var palette
    @Environment(\.scenePhase) private var scenePhase
    @State private var canPin = true
    @State private var requesting = false
    @State private var showAchievements = false
    @State private var showSignInHelp = false

    private var remindersOn: Bool {
        notifications.isAuthorized && model.settings.remindersEnabled != false
    }

    var body: some View {
        Form {
            Group {
                Section {
                    DatePicker("Daily time", selection: model.binding(\.dropTimeDate), displayedComponents: .hourAndMinute)
                    if notifications.authorizationStatus == .denied {
                        Button("Allow notifications in Settings") {
                            if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                        }
                    } else {
                        Toggle("Notifications", isOn: Binding(get: { remindersOn }, set: toggleNotifications))
                            .tint(palette.track)
                            .disabled(requesting)
                    }
                    if remindersOn {
                        Picker("Frequency", selection: model.binding(\.nudgeIntensity)) {
                            ForEach(NudgeIntensity.allCases) { Text($0.title).tag($0) }
                        }
                        NavigationLink {
                            QuietHoursView(model: model)
                        } label: {
                            LabeledContent("Quiet hours", value: quietLabel)
                        }
                    }
                } header: {
                    Text("Daily word").foregroundStyle(palette.secondary)
                }
                Section {
                    if canPin {
                        Toggle("Pin words", isOn: model.binding(\.allowsPinning))
                            .tint(palette.track)
                    } else {
                        Button("Allow Live Activities in Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                        }
                    }
                } header: {
                    Text("Lock Screen").foregroundStyle(palette.secondary)
                } footer: {
                    Text(canPin
                        ? "Tap the pin on Today to show the word on your Lock Screen and in the Dynamic Island."
                        : "Live Activities are off for Sublex in iOS Settings, so words can’t be pinned.")
                        .foregroundStyle(palette.secondary)
                }
                Section {
                    NavigationLink {
                        ThemeView(model: model)
                    } label: {
                        LabeledContent("Theme", value: model.settings.theme.title)
                    }
                    Picker("Pronunciation", selection: $model.pronunciationStyle) {
                        Text("Simple").tag(PronunciationStyle.simple)
                        Text("IPA").tag(PronunciationStyle.ipa)
                    }
                    Toggle("Show definition on widget", isOn: Binding(
                        get: { model.settings.widgetDisplay == .wordAndDefinition },
                        set: { shown in model.updateSettings { $0.widgetDisplay = shown ? .wordAndDefinition : .wordOnly } }
                    ))
                    .tint(palette.track)
                } header: {
                    Text("Appearance").foregroundStyle(palette.secondary)
                }
                Section {
                    Button(action: openAchievements) {
                        LabeledContent("Achievements") {
                            if !model.isGameCenterAuthenticated { Text("Signed out") }
                        }
                        .foregroundStyle(palette.foreground)
                    }
                    LabeledContent("iCloud Sync", value: model.cloudSyncStatus.label)
                } header: {
                    Text("Progress").foregroundStyle(palette.secondary)
                } footer: {
                    if model.cloudSyncStatus == .unavailable {
                        Text("Check that you’re signed in to iCloud. Sublex tries again each time you open it.")
                            .foregroundStyle(palette.secondary)
                    }
                }
                Section {
                    Link("Privacy Policy", destination: URL(string: "https://drjonah.github.io/sublex/privacy.html")!)
                    Link("GitHub", destination: URL(string: "https://github.com/drjonah/sublex")!)
                } header: {
                    Text("About").foregroundStyle(palette.secondary)
                } footer: {
                    Text(AppVersion.label()).foregroundStyle(palette.secondary).frame(maxWidth: .infinity).padding(.top, 20)
                }
            }
            .cardRows(palette)
        }
        .listBackground(palette.grouped)
        .navigationTitle("Settings")
        .onChange(of: scenePhase, initial: true) { canPin = model.areLiveActivitiesEnabled }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .task {
            await notifications.refreshStatus()
            model.authenticateGameCenter()
        }
        .sheet(isPresented: $showAchievements) {
            GameCenterAchievementsSheet()
        }
        .alert("Sign in to Game Center", isPresented: $showSignInHelp) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Open the iOS Settings app, choose Game Center and sign in. Then come back to see your achievements.")
        }
    }

    private var quietLabel: String {
        let start = model.settings.quietStartDate
        let end = model.settings.quietEndDate
        if start == end { return "Off" }
        return "\(start.formatted(date: .omitted, time: .shortened)) – \(end.formatted(date: .omitted, time: .shortened))"
    }

    private func openAchievements() {
        if model.isGameCenterAuthenticated {
            showAchievements = true
        } else if !model.signInToGameCenter() {
            showSignInHelp = true
        }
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
    @Environment(\.palette) private var palette

    var body: some View {
        Form {
            Section {
                DatePicker("From", selection: model.binding(\.quietStartDate), displayedComponents: .hourAndMinute)
                DatePicker("Until", selection: model.binding(\.quietEndDate), displayedComponents: .hourAndMinute)
            } footer: {
                Text("Reminders are silent during these hours. Set both times to the same value to turn quiet hours off.")
                    .foregroundStyle(palette.secondary)
            }
            .cardRows(palette)
        }
        .listBackground(palette.grouped)
        .navigationTitle("Quiet hours")
        .navigationBarTitleDisplayMode(.inline)
    }
}
