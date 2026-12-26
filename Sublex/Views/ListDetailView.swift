import SwiftUI

struct ListDetailView: View {
    let model: AppModel
    let listID: UUID
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    @State private var query = ""
    @State private var searching = false
    @State private var showRename = false
    @State private var renameText = ""
    @State private var confirmDelete = false

    var body: some View {
        if let list = model.lists.first(where: { $0.id == listID }) {
            let words = model.words(in: list, query: query)
            List(words) { word in
                NavigationLink(value: word) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(word.word).font(.system(.title2, design: .serif))
                        Text(word.definition).font(.subheadline).foregroundStyle(palette.secondary)
                    }
                    .padding(.vertical, 6)
                }
                .listRowBackground(palette.background)
                .listRowSeparatorTint(palette.line)
                .swipeActions(allowsFullSwipe: false) {
                    Button("Remove", role: .destructive) { model.removeWord(word.id, from: listID) }
                }
                .contextMenu {
                    Button("Remove from list", role: .destructive) { model.removeWord(word.id, from: listID) }
                }
            }
            .listStyle(.plain)
            .listBackground(palette.background)
            .overlay {
                if words.isEmpty {
                    if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        ContentUnavailableView("No saved words", systemImage: "bookmark",
                                               description: Text("Use the bookmark on a word to add it here.")
                                                   .foregroundStyle(palette.secondary))
                    } else {
                        ContentUnavailableView.search(text: query)
                    }
                }
            }
            .navigationTitle(list.name)
            .sublexSearch(text: $query, presented: $searching, prompt: "Search words and definitions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu("List options", systemImage: "ellipsis") {
                        Button("Rename", systemImage: "pencil") {
                            renameText = list.name
                            showRename = true
                        }
                        Button("Delete list", systemImage: "trash", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .alert("Rename list", isPresented: $showRename) {
                TextField("List name", text: $renameText)
                Button("Cancel", role: .cancel) {}
                Button("Save") { model.renameList(listID, to: renameText) }
                    .disabled(renameText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .confirmationDialog("Delete this list?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    model.deleteList(listID)
                    dismiss()
                }
            }
        }
    }
}
