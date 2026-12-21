import SwiftUI

struct BookmarkSheet: View {
    @ObservedObject var model: AppModel
    let wordID: String
    @Environment(\.dismiss) private var dismiss
    @State private var newName = ""
    @State private var showNew = false

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                List {
                    ForEach(model.lists) { list in
                        Button {
                            model.toggleWord(wordID, in: list.id)
                        } label: {
                            HStack {
                                Text(list.name)
                                    .font(Theme.serif(20))
                                    .foregroundStyle(Theme.foreground)
                                Spacer()
                                if list.contains(wordID) {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Theme.foreground)
                                }
                            }
                        }
                        .listRowBackground(Theme.background)
                    }
                    Button {
                        showNew = true
                    } label: {
                        Text("+ New list")
                            .font(Theme.sans(16))
                            .foregroundStyle(Theme.foreground)
                    }
                    .listRowBackground(Theme.background)
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Save to list")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(Theme.foreground)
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
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
