import SwiftUI

struct ArchiveView: View {
    let model: AppModel
    let notifications: NotificationManager
    @Binding var showReview: Bool
    @Environment(\.palette) private var palette
    @State private var showSettings = DemoSeed.wantsSettings
    @State private var searching = false
    @State private var query = ""
    @State private var filter: HistoryFilter = .all
    @State private var showNewList = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if !searching { lists }
                history
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(palette.background)
        .navigationTitle("Archive")
        .sublexSearch(text: $query, presented: $searching, prompt: "Search history")
        #if DEBUG
        .task {
            if DemoSeed.wantsArchiveSearch {
                // The toolbar's native search field is installed at presentation.
                try? await Task.sleep(for: .milliseconds(450))
                guard !Task.isCancelled else { return }
                searching = true
                query = "Dec"
            }
        }
        #endif
        .onChange(of: searching) { _, active in
            if !active {
                filter = .all
                query = ""
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if model.canReview {
                    Button("Flashcards", systemImage: "rectangle.on.rectangle.angled") { showReview = true }
                }
                Button("Settings", systemImage: "gearshape") { showSettings = true }
            }
        }
        .navigationDestination(isPresented: $showSettings) {
            SettingsView(model: model, notifications: notifications)
        }
        .navigationDestination(for: Word.self) { WordDetailView(model: model, word: $0) }
        .navigationDestination(for: UUID.self) { ListDetailView(model: model, listID: $0) }
        .newListAlert(isPresented: $showNewList) { model.createList(named: $0) }
    }

    private var lists: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                sectionTitle("Lists")
                Spacer()
                if !model.lists.isEmpty {
                    NavigationLink { AllListsView(model: model) } label: {
                        Text("See all").font(.subheadline).frame(minHeight: 44)
                    }
                }
                Button { showNewList = true } label: {
                    Label("New list", systemImage: "plus")
                        .labelStyle(.iconOnly).frame(width: 44, height: 44)
                }
            }
            if !model.lists.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 10) {
                        ForEach(model.lists) { list in
                            NavigationLink(value: list.id) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(list.name).font(.body.weight(.medium)).lineLimit(1)
                                    Text(list.wordCount.counted("word"))
                                        .font(.caption).foregroundStyle(palette.secondary)
                                }
                                .frame(minWidth: 110, maxWidth: 200, alignment: .leading)
                                .padding(.horizontal, 14).padding(.vertical, 10)
                                .background(palette.raised, in: .rect(cornerRadius: 14))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private var history: some View {
        let entries = model.history(query: query, filter: filter)
        return LazyVStack(alignment: .leading, spacing: 0) {
            HStack {
                sectionTitle("History")
                Spacer()
                if searching {
                    Menu {
                        Picker("Filter", selection: $filter) {
                            ForEach(HistoryFilter.allCases) { Text($0.title).tag($0) }
                        }
                    } label: {
                        Label(filter.title, systemImage: "line.3.horizontal.decrease.circle")
                            .font(.subheadline)
                            .frame(minHeight: 44)
                    }
                    .accessibilityLabel("Filter history, \(filter.title)")
                }
            }
            if entries.isEmpty {
                Text(searching ? "No matching words." : "Learned and missed words will appear here.")
                    .foregroundStyle(palette.secondary).padding(.vertical)
            }
            ForEach(entries) { entry in
                NavigationLink(value: entry.word) {
                    HistoryRow(entry: entry, saved: model.isSaved(entry.id))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title.uppercased()).font(.caption.weight(.medium)).tracking(1.2)
            .foregroundStyle(palette.secondary)
    }
}

private struct HistoryRow: View {
    let entry: HistoryEntry
    let saved: Bool
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) :
                AnyLayout(HStackLayout(alignment: .firstTextBaseline))
            layout {
                Text(entry.word.word).font(.system(.title2, design: .serif))
                if !typeSize.isAccessibilitySize { Spacer() }
                Text("\(entry.date.formatted(.dateTime.month(.abbreviated).day())) · \(entry.word.historyTag)")
                    .font(.footnote).foregroundStyle(palette.secondary)
                if saved { Image(systemName: "bookmark.fill").font(.caption).accessibilityLabel("Saved") }
            }
            if entry.missed {
                Label("Missed", systemImage: "clock.arrow.circlepath")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(palette.secondary)
            }
            Text(entry.word.definition).font(.subheadline).foregroundStyle(.primary.opacity(0.8))
                .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 14)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { VStack(spacing: 0) { Divider() } }
    }
}

private struct NewListAlert: ViewModifier {
    @Binding var isPresented: Bool
    let create: (String) -> Void
    @State private var name = ""

    func body(content: Content) -> some View {
        content.alert("New list", isPresented: $isPresented) {
            TextField("List name", text: $name)
            Button("Cancel", role: .cancel) { name = "" }
            Button("Create") {
                create(name)
                name = ""
            }
            .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }
}

extension Int {
    /// "1 word", "2 words".
    func counted(_ noun: String) -> String { "\(self) \(noun)\(self == 1 ? "" : "s")" }
}

extension View {
    func newListAlert(isPresented: Binding<Bool>, create: @escaping (String) -> Void) -> some View {
        modifier(NewListAlert(isPresented: isPresented, create: create))
    }

    @ViewBuilder
    func sublexSearch(text: Binding<String>, presented: Binding<Bool>, prompt: LocalizedStringKey) -> some View {
        if #available(iOS 26, *) {
            searchable(text: text, isPresented: presented, placement: .toolbar, prompt: prompt)
                .searchToolbarBehavior(.minimize)
        } else {
            searchable(text: text, isPresented: presented, placement: .navigationBarDrawer, prompt: prompt)
        }
    }
}
