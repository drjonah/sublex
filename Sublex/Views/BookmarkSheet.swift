import SwiftUI

struct BookmarkSheet: View {
    let model: AppModel
    let wordID: String
    @Environment(\.dismiss) private var dismiss
    @State private var showNew = false

    var body: some View {
        NavigationStack {
            ZStack {
                SublexTheme.background.ignoresSafeArea()
                List {
                    ForEach(model.lists) { list in
                        Button {
                            if list.contains(wordID) {
                                model.removeWord(wordID, from: list.id)
                            } else {
                                model.addWord(wordID, to: list.id)
                            }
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
            .newListAlert(isPresented: $showNew) { name in
                if let list = model.createList(named: name) { model.addWord(wordID, to: list.id) }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
