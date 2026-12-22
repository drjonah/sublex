import SwiftUI

struct TodayView: View {
    @ObservedObject var model: AppModel
    @EnvironmentObject private var speech: PronunciationService
    @State private var showBookmark = false

    var body: some View {
        ZStack {
            SublexTheme.background.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                header
                Spacer(minLength: 24)
                if let word = model.today {
                    WordCard(word: word, onSpeak: { speech.speak(word: word.word) })
                        .id(word.id)
                        .transition(.opacity)
                } else {
                    Text("You're all caught up.")
                        .font(SublexTheme.title(34))
                        .foregroundStyle(SublexTheme.foreground)
                }
                Spacer(minLength: 24)
                actions
            }
            .padding(.horizontal, SublexTheme.margin)
            .padding(.bottom, 88)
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
                .font(SublexTheme.label(13, weight: .medium))
                .tracking(0.8)
                .foregroundStyle(SublexTheme.secondary)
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
            .font(SublexTheme.body(16))
            .foregroundStyle(SublexTheme.secondary)
        }
        .padding(.top, 12)
    }

    private var actions: some View {
        VStack(spacing: 18) {
            Button {
                model.learn()
            } label: {
                Text(model.isLearned ? "Learned" : "I know this word")
                    .font(SublexTheme.label(18, weight: .medium))
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .foregroundStyle(SublexTheme.background)
                    .background(SublexTheme.foreground.opacity(model.isLearned ? 0.4 : 1), in: RoundedRectangle(cornerRadius: SublexTheme.controlRadius))
            }
            .disabled(model.isLearned || model.today == nil)
            if !model.isLearned && model.today != nil {
                Button { model.skip() } label: {
                    Text("Already know it · Skip →")
                        .font(SublexTheme.body(15))
                        .foregroundStyle(SublexTheme.secondary)
                }
            }
        }
    }
}

struct WordCard: View {
    let word: Word
    var onSpeak: () -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(word.word)
                .font(SublexTheme.word(68))
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .foregroundStyle(SublexTheme.foreground)
            PhoneticLine(word: word, onSpeak: onSpeak)
            Text(word.definition)
                .font(SublexTheme.body(22))
                .foregroundStyle(SublexTheme.foreground)
            Text(word.example)
                .font(SublexTheme.serif(20, italic: true))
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
            .padding(.top, 4)
        }
    }
}

struct PhoneticLine: View {
    let word: Word
    var onSpeak: () -> Void
    var size: CGFloat = 18

    var body: some View {
        HStack(spacing: 8) {
            Text(word.phonetic)
            Text("·")
            Text(word.tag)
                .italic(!word.isCulture)
                .tracking(word.isCulture ? 1.5 : 0)
            Button(action: onSpeak) {
                Image(systemName: "speaker.wave.2")
                    .font(SublexTheme.body(size - 1))
                    .foregroundStyle(SublexTheme.foreground)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Pronounce \(word.word)")
        }
        .font(SublexTheme.body(size))
        .foregroundStyle(SublexTheme.secondary)
    }
}
