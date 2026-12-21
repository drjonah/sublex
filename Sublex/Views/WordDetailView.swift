import SwiftUI

struct WordDetailView: View {
    @ObservedObject var model: AppModel
    let word: Word
    @Environment(\.openURL) private var openURL
    @State private var showBookmark = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text(word.word)
                        .font(Theme.serif(48))
                        .minimumScaleFactor(0.5)
                        .foregroundStyle(Theme.foreground)
                    HStack(spacing: 8) {
                        Text(word.phonetic)
                        Text("·")
                        Text(word.tag)
                            .italic(!word.isCulture)
                            .tracking(word.isCulture ? 1.5 : 0)
                    }
                    .font(Theme.serif(18))
                    .foregroundStyle(Theme.secondary)
                    Text(word.definition)
                        .font(Theme.sans(20))
                        .foregroundStyle(Theme.foreground)
                    Text(word.example)
                        .font(Theme.serif(18, italic: true))
                        .foregroundStyle(Theme.foreground.opacity(0.75))
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(word.links, id: \.url) { link in
                            Button { openURL(link.url) } label: {
                                HStack(spacing: 8) {
                                    Text(link.title)
                                    Image(systemName: "arrow.up.right")
                                }
                                .font(Theme.sans(16))
                                .foregroundStyle(Theme.foreground)
                                .padding(.horizontal, 16).padding(.vertical, 12)
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.secondary.opacity(0.35)))
                            }
                        }
                    }
                }
                .padding(24)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: 16) {
                    ShareLink(item: word.shareText) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    Button { showBookmark = true } label: {
                        Image(systemName: model.isSaved(word.id) ? "bookmark.fill" : "bookmark")
                    }
                    .accessibilityLabel("Add to list")
                }
                .foregroundStyle(Theme.foreground)
            }
        }
        .sheet(isPresented: $showBookmark) {
            BookmarkSheet(model: model, wordID: word.id)
        }
    }
}
