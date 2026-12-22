import SwiftUI

struct AllListsView: View {
    @ObservedObject var model: AppModel
    @State private var query = ""
    @State private var sort: ListSort = .recent
    @State private var showNewList = false
    @State private var newListName = ""
    @State private var selectedList: WordList?

    var body: some View {
        ZStack {
            SublexTheme.background.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    TextField("Search lists", text: $query)
                        .font(SublexTheme.body(16))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Menu {
                        ForEach(ListSort.allCases) { option in
                            Button(option.title) { sort = option }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(sort.title)
                            Image(systemName: "chevron.down")
                        }
                        .font(SublexTheme.body(14))
                        .foregroundStyle(SublexTheme.foreground)
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: SublexTheme.rowHeight)
                .overlay(
                    RoundedRectangle(cornerRadius: SublexTheme.cardRadius)
                        .stroke(SublexTheme.hairline, lineWidth: SublexTheme.hairlineWidth)
                )

                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(model.sortedLists(query: query, sort: sort)) { list in
                            Button { selectedList = list } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(list.name)
                                            .font(SublexTheme.title(20))
                                            .foregroundStyle(SublexTheme.foreground)
                                        Text("\(list.wordCount) word\(list.wordCount == 1 ? "" : "s")")
                                            .font(SublexTheme.body(13))
                                            .foregroundStyle(SublexTheme.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(SublexTheme.body(13))
                                        .foregroundStyle(SublexTheme.secondary)
                                }
                                .frame(minHeight: 56)
                            }
                            .buttonStyle(.plain)
                            Rectangle().fill(SublexTheme.hairline).frame(height: SublexTheme.hairlineWidth)
                        }
                        if model.sortedLists(query: query, sort: sort).isEmpty {
                            Text(query.isEmpty ? "No lists yet." : "No matching lists.")
                                .font(SublexTheme.body(16))
                                .foregroundStyle(SublexTheme.secondary)
                                .padding(.top, 16)
                        }
                    }
                }
            }
            .padding(.horizontal, SublexTheme.margin)
            .padding(.top, 8)
        }
        .toolbar(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Lists")
                    .font(SublexTheme.title(22))
                    .foregroundStyle(SublexTheme.foreground)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { showNewList = true } label: {
                    Text("+ New")
                        .font(SublexTheme.body(16))
                        .foregroundStyle(SublexTheme.foreground)
                }
            }
        }
        .toolbarBackground(SublexTheme.background, for: .navigationBar)
        .alert("New list", isPresented: $showNewList) {
            TextField("List name", text: $newListName)
            Button("Cancel", role: .cancel) { newListName = "" }
            Button("Create") {
                if let list = model.createList(named: newListName) {
                    selectedList = list
                }
                newListName = ""
            }
        }
        .navigationDestination(item: $selectedList) { list in
            ListDetailView(model: model, listID: list.id)
        }
    }
}
