import SwiftUI

struct AllListsView: View {
    let model: AppModel
    @State private var searching = false
    @State private var query = ""
    @State private var sort: ListSort = .recent
    @State private var showNewList = false
    @State private var newListName = ""
    @State private var selectedList: WordList?

    var body: some View {
        let results = model.sortedLists(query: query, sort: sort)
        List(results) { list in
            NavigationLink(value: list.id) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(list.name).font(.system(.title3, design: .serif))
                    Text("\(list.wordCount) word\(list.wordCount == 1 ? "" : "s")")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                .padding(.vertical, 5)
            }
        }
        .listStyle(.plain)
        .overlay {
            if results.isEmpty {
                if query.isEmpty {
                    ContentUnavailableView("No lists yet", systemImage: "bookmark",
                                           description: Text("Tap + to create your first list."))
                } else { ContentUnavailableView.search(text: query) }
            }
        }
        .navigationTitle("Lists")
        .sublexSearch(text: $query, presented: $searching, prompt: "Search lists")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Menu("Sort lists", systemImage: "arrow.up.arrow.down") {
                    Picker("Sort by", selection: $sort) {
                        ForEach(ListSort.allCases) { Text($0.title).tag($0) }
                    }
                }
                Button("New list", systemImage: "plus") { showNewList = true }
            }
        }
        .alert("New list", isPresented: $showNewList) {
            TextField("List name", text: $newListName)
            Button("Cancel", role: .cancel) { newListName = "" }
            Button("Create") {
                selectedList = model.createList(named: newListName)
                newListName = ""
            }
            .disabled(newListName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .navigationDestination(item: $selectedList) { ListDetailView(model: model, listID: $0.id) }
    }
}
