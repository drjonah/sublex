import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var notifications: NotificationManager
    @State private var showDropTime = false
    @State private var showQuietHours = false
    @State private var dropDraft = Date()
    @State private var quietStartDraft = Date()
    @State private var quietEndDraft = Date()
    @State private var confirmReset = false

    var body: some View {
        ZStack {
            SublexTheme.background.ignoresSafeArea()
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
                        .padding(.horizontal, 12)
                        .frame(minHeight: SublexTheme.rowHeight)
                    }
                    section("DAILY WORD") {
                        settingsRow("Drop time", value: model.settings.dropTimeLabel) {
                            dropDraft = model.settings.dropTimeDate
                            showDropTime = true
                        }
                        hairline
                        Menu {
                            ForEach(WordMix.allCases) { mix in
                                Button(mix.title) { model.setWordMix(mix) }
                            }
                        } label: {
                            settingsRowLabel("Word mix", value: model.settings.wordMix.title)
                        }
                    }
                    section("NOTIFICATIONS") {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Intensity")
                                .font(SublexTheme.body(17))
                                .foregroundStyle(SublexTheme.foreground)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 12)
                            MonoSegment(
                                options: NudgeIntensity.allCases.map { ($0, $0.title) },
                                selection: Binding(
                                    get: { model.settings.nudgeIntensity },
                                    set: { model.setNudgeIntensity($0) }
                                )
                            )
                            .padding(.bottom, 12)
                        }
                        .padding(.horizontal, 16)
                        hairline
                        settingsRow("Quiet hours", value: model.settings.quietHoursLabel) {
                            quietStartDraft = model.settings.quietStartDate
                            quietEndDraft = model.settings.quietEndDate
                            showQuietHours = true
                        }
                        hairline
                        HStack {
                            Text("Notifications")
                                .font(SublexTheme.body(17))
                                .foregroundStyle(SublexTheme.foreground)
                            Spacer()
                            Text(notifications.statusLabel)
                                .font(SublexTheme.body(16))
                                .foregroundStyle(SublexTheme.secondary)
                        }
                        .padding(.horizontal, 16)
                        .frame(height: SublexTheme.rowHeight)
                        if !notifications.isAuthorized {
                            hairline
                            Button {
                                Task {
                                    await notifications.requestAuthorization()
                                    model.syncNotifications()
                                }
                            } label: {
                                HStack {
                                    Text("Enable notifications")
                                        .font(SublexTheme.body(17))
                                        .foregroundStyle(SublexTheme.foreground)
                                    Spacer()
                                }
                                .padding(.horizontal, 16)
                                .frame(height: SublexTheme.rowHeight)
                            }
                            .buttonStyle(.plain)
                            .disabled(notifications.authorizationStatus == .denied)
                        }
                        hairline
                        Button {
                            notifications.sendTestNudge(word: model.today)
                        } label: {
                            HStack {
                                Text("Send test nudge (5s)")
                                    .font(SublexTheme.body(17))
                                    .foregroundStyle(SublexTheme.foreground)
                                Spacer()
                            }
                            .padding(.horizontal, 16)
                            .frame(height: SublexTheme.rowHeight)
                        }
                        .buttonStyle(.plain)
                    }
                    section("WIDGET") {
                        Menu {
                            ForEach(WidgetDisplay.allCases) { display in
                                Button(display.title) { model.setWidgetDisplay(display) }
                            }
                        } label: {
                            settingsRowLabel("Display", value: model.settings.widgetDisplay.title)
                        }
                    }
                    #if DEBUG
                    section("DEVELOPER") {
                        Button {
                            model.seedTwoWeeksOfDemoHistory()
                        } label: {
                            HStack {
                                Text("Seed 2 weeks of demo history")
                                    .font(SublexTheme.body(17))
                                    .foregroundStyle(SublexTheme.foreground)
                                Spacer()
                            }
                            .padding(.horizontal, 16)
                            .frame(height: SublexTheme.rowHeight)
                        }
                        .buttonStyle(.plain)
                        hairline
                        Button { confirmReset = true } label: {
                            HStack {
                                Text("Reset local data")
                                    .font(SublexTheme.body(17))
                                    .foregroundStyle(SublexTheme.foreground)
                                Spacer()
                            }
                            .padding(.horizontal, 16)
                            .frame(height: SublexTheme.rowHeight)
                        }
                        .buttonStyle(.plain)
                    }
                    #endif
                    Text(AppVersion.label())
                        .font(SublexTheme.body(13))
                        .foregroundStyle(SublexTheme.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
                        .padding(.bottom, 12)
                }
                .padding(.horizontal, SublexTheme.margin)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
        }
        .toolbar(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Settings")
                    .font(SublexTheme.title(22))
                    .foregroundStyle(SublexTheme.foreground)
            }
        }
        .toolbarBackground(SublexTheme.background, for: .navigationBar)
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
        .confirmationDialog("Reset local data?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Reset", role: .destructive) { model.resetLocalData() }
        }
        .task { await notifications.refreshStatus() }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(SublexTheme.label(12, weight: .medium))
                .tracking(1.2)
                .foregroundStyle(SublexTheme.secondary)
            VStack(spacing: 0) {
                content()
            }
            .overlay(
                RoundedRectangle(cornerRadius: SublexTheme.cardRadius)
                    .stroke(SublexTheme.hairline, lineWidth: SublexTheme.hairlineWidth)
            )
        }
    }

    private func settingsRow(_ title: String, value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            settingsRowLabel(title, value: value)
        }
        .buttonStyle(.plain)
    }

    private func settingsRowLabel(_ title: String, value: String) -> some View {
        HStack {
            Text(title)
                .font(SublexTheme.body(17))
                .foregroundStyle(SublexTheme.foreground)
            Spacer()
            Text(value)
                .font(SublexTheme.body(16))
                .foregroundStyle(SublexTheme.secondary)
            Image(systemName: "chevron.right")
                .font(SublexTheme.body(13))
                .foregroundStyle(SublexTheme.secondary)
        }
        .padding(.horizontal, 16)
        .frame(height: SublexTheme.rowHeight)
        .contentShape(Rectangle())
    }

    private var hairline: some View {
        Rectangle().fill(SublexTheme.hairline).frame(height: SublexTheme.hairlineWidth)
    }

    private func pickerSheet<Content: View>(title: String, @ViewBuilder content: () -> Content, onSave: @escaping () -> Void) -> some View {
        NavigationStack {
            ZStack {
                SublexTheme.background.ignoresSafeArea()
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
                    .foregroundStyle(SublexTheme.foreground)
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
                        .font(SublexTheme.body(15))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .foregroundStyle(selection == value ? SublexTheme.background : SublexTheme.foreground)
                        .background(selection == value ? SublexTheme.foreground : Color.clear, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .overlay(Capsule().stroke(SublexTheme.hairline, lineWidth: SublexTheme.hairlineWidth))
    }
}
