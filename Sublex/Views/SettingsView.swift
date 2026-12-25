import SwiftUI

struct SettingsView: View {
    @Bindable var model: AppModel
    @ObservedObject var notifications: NotificationManager
    @Environment(\.openURL) private var openURL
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
            Section("Daily word") {
                DatePicker("Daily time", selection: model.binding(\.dropTimeDate), displayedComponents: .hourAndMinute)
                if notifications.authorizationStatus == .denied {
                    Button("Allow notifications in Settings") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                    }
                } else {
                    Toggle("Notifications", isOn: Binding(get: { remindersOn }, set: toggleNotifications))
                        .tint(SublexTheme.switchTint)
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
            }
            Section {
                if canPin {
                    Toggle("Pin words", isOn: model.binding(\.allowsPinning))
                        .tint(SublexTheme.switchTint)
                } else {
                    Button("Allow Live Activities in Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                }
            } header: {
                Text("Lock Screen")
            } footer: {
                Text(canPin
                    ? "Tap the pin on Today to show the word on your Lock Screen and in the Dynamic Island."
                    : "Live Activities are off for Sublex in iOS Settings, so words can’t be pinned.")
            }
            Section("Appearance") {
                Picker("Theme", selection: model.binding(\.appearance)) {
                    ForEach(AppearanceMode.allCases) { Text($0.rawValue.capitalized).tag($0) }
                }
                Picker("Pronunciation", selection: $model.pronunciationStyle) {
                    Text("Simple").tag(PronunciationStyle.simple)
                    Text("IPA").tag(PronunciationStyle.ipa)
                }
                Toggle("Show definition on widget", isOn: Binding(
                    get: { model.settings.widgetDisplay == .wordAndDefinition },
                    set: { shown in model.updateSettings { $0.widgetDisplay = shown ? .wordAndDefinition : .wordOnly } }
                ))
                .tint(SublexTheme.switchTint)
            }
            Section {
                Button(action: openAchievements) {
                    LabeledContent("Achievements") {
                        if !model.isGameCenterAuthenticated { Text("Signed out") }
                    }
                }
                LabeledContent("iCloud Sync", value: model.cloudSyncStatus.label)
            } header: {
                Text("Progress")
            } footer: {
                if model.cloudSyncStatus == .unavailable {
                    Text("Check that you’re signed in to iCloud. Sublex tries again each time you open it.")
                }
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
    var body: some View {
        Form {
            Section {
                DatePicker("From", selection: model.binding(\.quietStartDate), displayedComponents: .hourAndMinute)
                DatePicker("Until", selection: model.binding(\.quietEndDate), displayedComponents: .hourAndMinute)
            } footer: {
                Text("Reminders are silent during these hours. Set both times to the same value to turn quiet hours off.")
            }
        }
        .navigationTitle("Quiet hours")
        .navigationBarTitleDisplayMode(.inline)
    }
}
