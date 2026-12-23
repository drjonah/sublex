import SwiftUI

struct BookmarkSheet: View {
    let model: AppModel
    let wordID: String
    @Environment(\.dismiss) private var dismiss
    @State private var newName = ""
    @State private var showNew = false

    var body: some View {
        NavigationStack {
            ZStack {
                SublexTheme.background.ignoresSafeArea()
                List {
                    ForEach(model.lists) { list in
                        Button {
                            model.toggleWord(wordID, in: list.id)
                        } label: {
                            HStack {
                                Text(list.name)
                                    .font(.system(.title3, design: .serif))
                                    .foregroundStyle(SublexTheme.foreground)
                                Spacer()
                                if list.contains(wordID) {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(SublexTheme.foreground)
                                }
                            }
                        }
                        .listRowBackground(SublexTheme.background)
                    }
                    Button {
                        showNew = true
                    } label: {
                        Label("New list", systemImage: "plus")
                            .font(.body)
                            .foregroundStyle(SublexTheme.foreground)
                    }
                    .listRowBackground(SublexTheme.background)
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Save to list")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(SublexTheme.foreground)
                }
            }
            .alert("New list", isPresented: $showNew) {
                TextField("List name", text: $newName)
                Button("Cancel", role: .cancel) { newName = "" }
                Button("Create") {
                    if let list = model.createList(named: newName) {
                        model.addWord(wordID, to: list.id)
                    }
                    newName = ""
                }
                .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
