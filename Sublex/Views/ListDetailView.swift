import SwiftUI

struct ListDetailView: View {
    @ObservedObject var model: AppModel
    let listID: UUID
    @Environment(\.dismiss) private var dismiss
    @State private var showRename = false
    @State private var renameText = ""
    @State private var confirmDelete = false
    @State private var selectedWord: Word?

    private var list: WordList? { model.lists.first { $0.id == listID } }

    var body: some View {
        ZStack {
            SublexTheme.background.ignoresSafeArea()
            if let list {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text(list.name)
                            .font(SublexTheme.title(34))
                            .foregroundStyle(SublexTheme.foreground)
                        Text("\(list.wordCount) word\(list.wordCount == 1 ? "" : "s")")
                            .font(SublexTheme.body(15))
                            .foregroundStyle(SublexTheme.secondary)
                        ForEach(model.words(in: list)) { word in
                            Button { selectedWord = word } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(word.word)
                                        .font(SublexTheme.word(24))
                                        .foregroundStyle(SublexTheme.foreground)
                                    Text(word.definition)
                                        .font(SublexTheme.body(15))
                                        .foregroundStyle(SublexTheme.secondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 10)
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button("Remove from list", role: .destructive) {
                                    model.removeWord(word.id, from: list.id)
                                }
                            }
                            Rectangle().fill(SublexTheme.hairline).frame(height: SublexTheme.hairlineWidth)
                        }
                    }
                    .padding(SublexTheme.margin)
                }
            }
        }
        .toolbar(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if let list {
                    HStack(spacing: 16) {
                        ShareLink(item: model.exportText(for: list)) {
                            Image(systemName: "square.and.arrow.up")
                        }
                        Menu {
                            Button("Rename") {
                                renameText = list.name
                                showRename = true
                            }
                            Button("Delete list", role: .destructive) { confirmDelete = true }
                        } label: {
                            Image(systemName: "ellipsis")
                        }
                    }
                    .foregroundStyle(SublexTheme.foreground)
                }
            }
        }
        .alert("Rename list", isPresented: $showRename) {
            TextField("List name", text: $renameText)
            Button("Cancel", role: .cancel) {}
            Button("Save") { model.renameList(listID, to: renameText) }
        }
        .confirmationDialog("Delete this list?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                model.deleteList(listID)
                dismiss()
            }
        }
        .navigationDestination(item: $selectedWord) { word in
            WordDetailView(model: model, word: word)
        }
        .onChange(of: model.lists) { _, lists in
            if !lists.contains(where: { $0.id == listID }) { dismiss() }
        }
    }
}
