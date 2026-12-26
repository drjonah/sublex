import SwiftUI

struct WordDetailView: View {
    let model: AppModel
    let word: Word
    @Environment(\.palette) private var palette
    @State private var showBookmark = false

    var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()
            ScrollView {
                WordCard(word: word, style: model.pronunciationStyle, compact: true)
                    .padding(SublexTheme.margin)
            }
        }
        .toolbar(.hidden, for: .tabBar)
        .toolbar(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                ShareLink(item: word.shareText(model.pronunciationStyle)) {
                    Image(systemName: "square.and.arrow.up")
                }
                Button { showBookmark = true } label: {
                    Image(systemName: model.isSaved(word.id) ? "bookmark.fill" : "bookmark")
                }
                .accessibilityLabel("Add to list")
            }
        }
        .sheet(isPresented: $showBookmark) {
            BookmarkSheet(model: model, wordID: word.id)
        }
    }
}
