import SwiftUI

struct TodayView: View {
    @ObservedObject var model: AppModel
    @Environment(\.openURL) private var openURL
    @State private var showBookmark = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                header
                Spacer(minLength: 24)
                if let word = model.today {
                    WordCard(word: word)
                        .id(word.id)
                        .transition(.opacity)
                } else {
                    Text("You're all caught up.")
                        .font(Theme.serif(34))
                        .foregroundStyle(Theme.foreground)
                }
                Spacer(minLength: 24)
                actions
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 16)
        }
        .animation(.easeInOut(duration: 0.3), value: model.today?.id)
        .sensoryFeedback(.success, trigger: model.isLearned)
        .sheet(isPresented: $showBookmark) {
            if let word = model.today {
                BookmarkSheet(model: model, wordID: word.id)
            }
        }
    }

    private var header: some View {
        HStack {
            Text(model.date.formatted(.dateTime.month(.abbreviated).day()).uppercased())
                .font(Theme.sans(15))
                .foregroundStyle(Theme.secondary)
            Spacer()
            HStack(spacing: 14) {
                if let word = model.today {
                    ShareLink(item: word.shareText) { Image(systemName: "square.and.arrow.up") }
                    Button { showBookmark = true } label: {
                        Image(systemName: model.isSaved(word.id) ? "bookmark.fill" : "bookmark")
                    }
                    .accessibilityLabel("Add to list")
                }
                HStack(spacing: 4) {
                    Image(systemName: "flame")
                    Text("\(model.streak)")
                }
            }
            .font(Theme.sans(16))
            .foregroundStyle(Theme.secondary)
        }
        .padding(.top, 12)
    }

    private var actions: some View {
        VStack(spacing: 18) {
            Button {
                model.learn()
            } label: {
                Text(model.isLearned ? "Learned" : "I know this word")
                    .font(Theme.sans(18))
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .foregroundStyle(Theme.background)
                    .background(Theme.foreground.opacity(model.isLearned ? 0.4 : 1), in: RoundedRectangle(cornerRadius: 18))
            }
            .disabled(model.isLearned || model.today == nil)
            if !model.isLearned && model.today != nil {
                Button { model.skip() } label: {
                    Text("Already know it · Skip →")
                        .font(Theme.sans(15))
                        .foregroundStyle(Theme.secondary)
                }
            }
        }
    }
}

private struct WordCard: View {
    let word: Word
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(word.word)
                .font(Theme.serif(68))
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .foregroundStyle(Theme.foreground)
            HStack(spacing: 8) {
                Text(word.phonetic)
                Text("·")
                Text(word.tag)
                    .italic(!word.isCulture)
                    .tracking(word.isCulture ? 1.5 : 0)
            }
            .font(Theme.serif(20))
            .foregroundStyle(Theme.secondary)
            Text(word.definition)
                .font(Theme.sans(22))
                .foregroundStyle(Theme.foreground)
            Text(word.example)
                .font(Theme.serif(20, italic: true))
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
            .padding(.top, 4)
        }
    }
}
