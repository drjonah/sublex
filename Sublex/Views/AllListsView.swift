import SwiftUI

struct AllListsView: View {
    let model: AppModel
    @Environment(\.palette) private var palette
    @State private var searching = false
    @State private var query = ""
    @State private var sort: ListSort = .recent
    @State private var showNewList = false
    @State private var selectedList: WordList?

    var body: some View {
        let results = ListCatalog.filtered(model.lists, query: query, sort: sort)
        List(results) { list in
            NavigationLink(value: list.id) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(list.name).font(.system(.title3, design: .serif))
                    Text(list.wordCount.counted("word"))
                        .font(.footnote).foregroundStyle(palette.secondary)
                }
                .padding(.vertical, 5)
            }
            .listRowBackground(palette.background)
            .listRowSeparatorTint(palette.line)
        }
        .listStyle(.plain)
        .listBackground(palette.background)
        .overlay {
            if results.isEmpty {
                if query.isEmpty {
                    ContentUnavailableView("No lists yet", systemImage: "bookmark",
                                           description: Text("Tap + to create your first list.")
                                               .foregroundStyle(palette.secondary))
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
        .newListAlert(isPresented: $showNewList) { selectedList = model.createList(named: $0) }
        .navigationDestination(item: $selectedList) { ListDetailView(model: model, listID: $0.id) }
    }
}
