import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var notifications: NotificationManager
    @State private var showDropTime = false
    @State private var showWordMix = false
    @State private var showQuietHours = false
    @State private var showWidget = false
    @State private var dropDraft = Date()
    @State private var quietStartDraft = Date()
    @State private var quietEndDraft = Date()

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    section("APPEARANCE") {
                        MonoSegment(
                            options: [
                                (AppearanceMode.light, "Light"),
                                (AppearanceMode.dark, "Dark"),
                                (AppearanceMode.system, "System")
                            ],
                            selection: Binding(
                                get: { model.settings.appearance },
                                set: { model.setAppearance($0) }
                            )
                        )
                    }
                    section("DAILY WORD") {
                        settingsRow("Drop time", value: model.settings.dropTimeLabel) {
                            dropDraft = model.settings.dropTimeDate
                            showDropTime = true
                        }
                        divider
                        settingsRow("Word mix", value: model.settings.wordMix.title) {
                            showWordMix = true
                        }
                    }
                    section("NUDGES") {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Intensity")
                                .font(Theme.sans(17))
                                .foregroundStyle(Theme.foreground)
                            MonoSegment(
                                options: NudgeIntensity.allCases.map { ($0, $0.title) },
                                selection: Binding(
                                    get: { model.settings.nudgeIntensity },
                                    set: { model.setNudgeIntensity($0) }
                                )
                            )
                        }
                        divider
                        settingsRow("Quiet hours", value: model.settings.quietHoursLabel) {
                            quietStartDraft = model.settings.quietStartDate
                            quietEndDraft = model.settings.quietEndDate
                            showQuietHours = true
                        }
                        divider
                        HStack {
                            Text("Notifications")
                                .font(Theme.sans(17))
                                .foregroundStyle(Theme.foreground)
                            Spacer()
                            Text(notifications.statusLabel)
                                .font(Theme.sans(16))
                                .foregroundStyle(Theme.secondary)
                        }
                        .padding(.vertical, 6)
                        if !notifications.isAuthorized {
                            Button {
                                Task { await notifications.requestAuthorization(); model.syncNotifications() }
                            } label: {
                                Text(notifications.authorizationStatus == .denied ? "Notifications are off in iOS Settings" : "Enable notifications")
                                    .font(Theme.sans(15))
                                    .foregroundStyle(Theme.foreground)
                            }
                            .buttonStyle(.plain)
                            .disabled(notifications.authorizationStatus == .denied)
                        }
                        divider
                        Button {
                            notifications.sendTestNudge(word: model.today)
                        } label: {
                            Text("Send test nudge (5s)")
                                .font(Theme.sans(15))
                                .foregroundStyle(Theme.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    section("WIDGET") {
                        settingsRow("Display", value: model.settings.widgetDisplay.title) {
                            showWidget = true
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Settings")
                    .font(Theme.serif(22))
                    .foregroundStyle(Theme.foreground)
            }
        }
        .toolbarBackground(Theme.background, for: .navigationBar)
        .sheet(isPresented: $showDropTime) {
            pickerSheet(title: "Drop time") {
                DatePicker("Drop time", selection: $dropDraft, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
            } onSave: {
                model.setDropTime(dropDraft)
            }
        }
        .sheet(isPresented: $showQuietHours) {
            pickerSheet(title: "Quiet hours") {
                VStack(spacing: 16) {
                    DatePicker("Starts", selection: $quietStartDraft, displayedComponents: .hourAndMinute)
                    DatePicker("Ends", selection: $quietEndDraft, displayedComponents: .hourAndMinute)
                }
                .padding(.horizontal, 24)
            } onSave: {
                model.setQuietHours(start: quietStartDraft, end: quietEndDraft)
            }
        }
        .confirmationDialog("Word mix", isPresented: $showWordMix, titleVisibility: .visible) {
            ForEach(WordMix.allCases) { mix in
                Button(mix.title) { model.setWordMix(mix) }
            }
        }
        .task { await notifications.refreshStatus() }
        .confirmationDialog("Widget display", isPresented: $showWidget, titleVisibility: .visible) {
            ForEach(WidgetDisplay.allCases) { display in
                Button(display.title) { model.setWidgetDisplay(display) }
            }
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(Theme.sans(12))
                .tracking(1.2)
                .foregroundStyle(Theme.secondary)
            content()
        }
    }

    private func settingsRow(_ title: String, value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .font(Theme.sans(17))
                    .foregroundStyle(Theme.foreground)
                Spacer()
                Text(value)
                    .font(Theme.sans(16))
                    .foregroundStyle(Theme.secondary)
                Image(systemName: "chevron.right")
                    .font(Theme.sans(13))
                    .foregroundStyle(Theme.secondary)
            }
            .padding(.vertical, 6)
        }
        .buttonStyle(.plain)
    }

    private var divider: some View {
        Rectangle().fill(Theme.secondary.opacity(0.2)).frame(height: 0.5)
    }

    private func pickerSheet<Content: View>(title: String, @ViewBuilder content: () -> Content, onSave: @escaping () -> Void) -> some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                content()
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        onSave()
                        showDropTime = false
                        showQuietHours = false
                    }
                    .foregroundStyle(Theme.foreground)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

struct MonoSegment<Value: Hashable>: View {
    let options: [(Value, String)]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.0) { value, title in
                Button {
                    selection = value
                } label: {
                    Text(title)
                        .font(Theme.sans(15))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .foregroundStyle(selection == value ? Theme.background : Theme.foreground)
                        .background(selection == value ? Theme.foreground : Color.clear, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .overlay(Capsule().stroke(Theme.secondary.opacity(0.35)))
    }
}
