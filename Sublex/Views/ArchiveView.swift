import SwiftUI

struct ArchiveView: View {
    @ObservedObject var model: AppModel
    @Binding var showSettings: Bool
    @State private var query = ""
    @State private var showNewList = false
    @State private var newListName = ""
    @State private var selectedList: WordList?
    @State private var selectedWord: Word?

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    searchField
                    listsSection
                    historySection
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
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
    }

    private var header: some View {
        HStack(alignment: .center) {
            Text("Archive")
                .font(Theme.serif(40))
                .foregroundStyle(Theme.foreground)
            Spacer()
            Button { showSettings = true } label: {
                Image(systemName: "gearshape")
                    .font(Theme.sans(20))
                    .foregroundStyle(Theme.foreground)
            }
            .accessibilityLabel("Settings")
        }
        .padding(.top, 8)
    }

    private var searchField: some View {
        TextField("Search learned words...", text: $query)
            .font(Theme.sans(16))
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 22)
                    .stroke(Theme.secondary.opacity(0.35))
            )
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
    }

    private var listsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("LISTS")
                .font(Theme.sans(12))
                .tracking(1.2)
                .foregroundStyle(Theme.secondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(model.lists) { list in
                        Button { selectedList = list } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(list.name)
                                    .font(Theme.serif(16))
                                    .foregroundStyle(Theme.foreground)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                                Text("\(list.wordCount) word\(list.wordCount == 1 ? "" : "s")")
                                    .font(Theme.sans(13))
                                    .foregroundStyle(Theme.secondary)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 14)
                            .frame(width: 136, alignment: .leading)
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.secondary.opacity(0.35)))
                        }
                        .buttonStyle(.plain)
                    }
                    Button { showNewList = true } label: {
                        VStack(spacing: 4) {
                            Text("+")
                                .font(Theme.sans(22))
                            Text("New")
                                .font(Theme.sans(13))
                        }
                        .foregroundStyle(Theme.foreground)
                        .frame(width: 58, height: 72)
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.secondary.opacity(0.35)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("New list")
                }
            }
        }
    }

    private var historySection: some View {
        let entries = model.history(query: query)
        return VStack(alignment: .leading, spacing: 0) {
            Text("HISTORY")
                .font(Theme.sans(12))
                .tracking(1.2)
                .foregroundStyle(Theme.secondary)
                .padding(.bottom, 8)
            if entries.isEmpty {
                Text(query.isEmpty ? "Words you learn will land here." : "No matching words.")
                    .font(Theme.sans(16))
                    .foregroundStyle(Theme.secondary)
                    .padding(.top, 12)
            } else {
                ForEach(entries) { entry in
                    Button { selectedWord = entry.word } label: {
                        historyRow(entry)
                    }
                    .buttonStyle(.plain)
                    Divider().overlay(Theme.secondary.opacity(0.2))
                }
            }
        }
    }

    private func historyRow(_ entry: HistoryEntry) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(entry.word.word)
                    .font(Theme.serif(26))
                    .foregroundStyle(Theme.foreground)
                Spacer()
                Text("\(Self.historyDate(entry.learnedAt)) · \(entry.word.historyTag)")
                    .font(Theme.sans(13))
                    .foregroundStyle(Theme.secondary)
                if model.isSaved(entry.word.id) {
                    Image(systemName: "bookmark.fill")
                        .font(Theme.sans(13))
                        .foregroundStyle(Theme.foreground)
                }
            }
            Text(entry.word.definition)
                .font(Theme.sans(15))
                .foregroundStyle(Theme.foreground.opacity(0.8))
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
