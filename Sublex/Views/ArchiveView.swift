import SwiftUI

struct ArchiveView: View {
    @ObservedObject var model: AppModel
    @Binding var showSettings: Bool
    @Binding var showReview: Bool
    @Binding var query: String
    @Binding var filter: HistoryFilter
    var searchActive: Bool
    var scrollToTopToken: Int
    @State private var showNewList = false
    @State private var newListName = ""
    @State private var selectedList: WordList?
    @State private var selectedWord: Word?
    @State private var showAllLists = false

    var body: some View {
        ZStack {
            SublexTheme.background.ignoresSafeArea()
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        Color.clear.frame(height: 0).id("archive-top")
                        header
                        if !searchActive {
                            reviewRow
                            listsSection
                        }
                        historySection
                    }
                    .padding(.horizontal, SublexTheme.compactMargin)
                    .padding(.bottom, 16)
                }
                .clipped()
                .onChange(of: scrollToTopToken) { _, _ in
                    withAnimation(.easeInOut(duration: 0.28)) {
                        proxy.scrollTo("archive-top", anchor: .top)
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Color.clear.frame(height: searchActive ? 124 : 112)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .alert("New list", isPresented: $showNewList) {
            TextField("List name", text: $newListName)
            Button("Cancel", role: .cancel) { newListName = "" }
            Button("Create") {
                _ = model.createList(named: newListName)
                newListName = ""
            }
        }
        .navigationDestination(item: $selectedList) { list in
            ListDetailView(model: model, listID: list.id)
        }
        .navigationDestination(item: $selectedWord) { word in
            WordDetailView(model: model, word: word)
        }
        .navigationDestination(isPresented: $showAllLists) {
            AllListsView(model: model)
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            Text("Archive")
                .font(SublexTheme.title(40))
                .foregroundStyle(SublexTheme.foreground)
            Spacer()
            Button { showSettings = true } label: {
                Image(systemName: "gearshape")
                    .font(SublexTheme.body(20))
                    .foregroundStyle(SublexTheme.foreground)
            }
            .accessibilityLabel("Settings")
        }
        .padding(.top, 8)
    }

    private var reviewRow: some View {
        Button { showReview = true } label: {
            HStack {
                Text("Review learned words")
                    .font(SublexTheme.body(16))
                    .foregroundStyle(SublexTheme.foreground)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(SublexTheme.body(13))
                    .foregroundStyle(SublexTheme.secondary)
            }
            .frame(minHeight: SublexTheme.rowHeight)
            .overlay(alignment: .bottom) {
                Rectangle().fill(SublexTheme.hairline).frame(height: SublexTheme.hairlineWidth)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Review learned words")
    }

    private var listsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("LISTS")
                    .font(SublexTheme.label(12, weight: .medium))
                    .tracking(1.2)
                    .foregroundStyle(SublexTheme.secondary)
                Spacer()
                Button { showAllLists = true } label: {
                    Text("See all (\(model.lists.count)) >")
                        .font(SublexTheme.body(13))
                        .foregroundStyle(SublexTheme.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("See all lists")
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(model.lists) { list in
                        Button { selectedList = list } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(list.name)
                                    .font(SublexTheme.title(16))
                                    .foregroundStyle(SublexTheme.foreground)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                                Text("\(list.wordCount) word\(list.wordCount == 1 ? "" : "s")")
                                    .font(SublexTheme.body(13))
                                    .foregroundStyle(SublexTheme.secondary)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 14)
                            .frame(width: 136, alignment: .leading)
                            .overlay(
                                RoundedRectangle(cornerRadius: SublexTheme.cardRadius)
                                    .stroke(SublexTheme.hairline, lineWidth: SublexTheme.hairlineWidth)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    Button { showNewList = true } label: {
                        VStack(spacing: 4) {
                            Text("+")
                                .font(SublexTheme.body(22))
                            Text("New")
                                .font(SublexTheme.body(13))
                        }
                        .foregroundStyle(SublexTheme.foreground)
                        .frame(width: 58, height: 72)
                        .overlay(
                            RoundedRectangle(cornerRadius: SublexTheme.cardRadius)
                                .stroke(SublexTheme.hairline, lineWidth: SublexTheme.hairlineWidth)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("New list")
                }
            }
        }
    }

    private var historySection: some View {
        let entries = model.history(query: searchActive ? query : "", filter: searchActive ? filter : .all)
        return VStack(alignment: .leading, spacing: 0) {
            Text("HISTORY")
                .font(SublexTheme.label(12, weight: .medium))
                .tracking(1.2)
                .foregroundStyle(SublexTheme.secondary)
                .padding(.bottom, 8)
            if entries.isEmpty {
                Text(searchActive && (!query.isEmpty || filter != .all) ? "No matching words." : "Words you learn will land here.")
                    .font(SublexTheme.body(16))
                    .foregroundStyle(SublexTheme.secondary)
                    .padding(.top, 12)
            } else {
                ForEach(entries) { entry in
                    Button { selectedWord = entry.word } label: {
                        historyRow(entry)
                    }
                    .buttonStyle(.plain)
                    Rectangle().fill(SublexTheme.hairline).frame(height: SublexTheme.hairlineWidth)
                }
            }
        }
    }

    private func historyRow(_ entry: HistoryEntry) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(entry.word.word)
                    .font(SublexTheme.word(26))
                    .foregroundStyle(SublexTheme.foreground)
                Spacer()
                Text("\(Self.historyDate(entry.learnedAt)) · \(entry.word.historyTag)")
                    .font(SublexTheme.body(13))
                    .foregroundStyle(SublexTheme.secondary)
                if model.isSaved(entry.word.id) {
                    Image(systemName: "bookmark.fill")
                        .font(SublexTheme.body(13))
                        .foregroundStyle(SublexTheme.foreground)
                }
            }
            Text(entry.word.definition)
                .font(SublexTheme.body(15))
                .foregroundStyle(SublexTheme.foreground.opacity(0.8))
                .lineLimit(2)
        }
        .padding(.vertical, 14)
    }

    private static func historyDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.dateFormat = "MMM d"
        return formatter.string(from: date)
    }
}
