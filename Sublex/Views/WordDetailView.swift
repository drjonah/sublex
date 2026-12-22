import SwiftUI

struct WordDetailView: View {
    @ObservedObject var model: AppModel
    let word: Word
    @EnvironmentObject private var speech: PronunciationService
    @Environment(\.openURL) private var openURL
    @State private var showBookmark = false

    var body: some View {
        ZStack {
            SublexTheme.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text(word.word)
                        .font(SublexTheme.word(48))
                        .minimumScaleFactor(0.5)
                        .foregroundStyle(SublexTheme.foreground)
                    PhoneticLine(word: word, onSpeak: { speech.speak(word: word.word) }, size: 17)
                    Text(word.definition)
                        .font(SublexTheme.body(20))
                        .foregroundStyle(SublexTheme.foreground)
                    Text(word.example)
                        .font(SublexTheme.serif(18, italic: true))
                        .foregroundStyle(SublexTheme.foreground.opacity(0.75))
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(word.links, id: \.url) { link in
                            Button { openURL(link.url) } label: {
                                HStack(spacing: 8) {
                                    Text(link.title)
                                    Image(systemName: "arrow.up.right")
                                }
                                .font(SublexTheme.body(16))
                                .foregroundStyle(SublexTheme.foreground)
                                .padding(.horizontal, 16).padding(.vertical, 12)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(SublexTheme.hairline, lineWidth: SublexTheme.hairlineWidth)
                                )
                            }
                        }
                    }
                }
                .padding(SublexTheme.margin)
            }
        }
        .toolbar(.visible, for: .navigationBar)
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
                .foregroundStyle(SublexTheme.foreground)
            }
        }
        .sheet(isPresented: $showBookmark) {
            BookmarkSheet(model: model, wordID: word.id)
        }
    }
}
