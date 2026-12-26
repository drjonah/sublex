import SwiftUI

struct TodayView: View {
    let model: AppModel
    @State private var showStreak = false
    @State private var showBookmark = false
    @State private var showPinHelp = false
    @State private var showPinningOff = false
    @Environment(\.openURL) private var openURL
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    Spacer(minLength: 0)
                    if let word = model.today {
                        WordCard(word: word, style: model.pronunciationStyle)
                            .id(word.id)
                            .transition(.opacity)
                    } else {
                        ContentUnavailableView("You’re all caught up", systemImage: "checkmark",
                                               description: Text("Explore your learned words in Archive.")
                                                   .foregroundStyle(palette.secondary))
                    }
                    Spacer(minLength: 0)
                    learnButton
                }
                .padding(.horizontal, SublexTheme.margin)
                .padding(.vertical, 10)
                .frame(minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(palette.background)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: model.today?.id)
        .sensoryFeedback(.success, trigger: model.isLearned) { !$0 && $1 }
        .sheet(isPresented: $showBookmark) {
            if let word = model.today { BookmarkSheet(model: model, wordID: word.id) }
        }
        .alert("Live Activities are off", isPresented: $showPinHelp) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Allow Live Activities for Sublex in iOS Settings to pin words to the Lock Screen and Dynamic Island.")
        }
        .alert("Pinning is off", isPresented: $showPinningOff) {
            Button("Turn On and Pin") { model.allowPinningAndPin() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Turn it on to show this word on your Lock Screen and in the Dynamic Island.")
        }
    }

    private func tapPin() {
        if !model.areLiveActivitiesEnabled {
            showPinHelp = true
        } else if !model.settings.allowsPinning {
            showPinningOff = true
        } else {
            model.togglePin()
        }
    }

    private var header: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) {
                dateLabel
                Spacer()
                actions
            }
            VStack(alignment: .leading, spacing: 4) {
                dateLabel
                actions
            }
        }
        .foregroundStyle(palette.secondary)
        .buttonStyle(.plain)
    }

    private var dateLabel: some View {
        Text(model.date.formatted(.dateTime.month(.abbreviated).day()).uppercased())
            .font(.footnote.weight(.medium)).tracking(0.8)
    }

    private var actions: some View {
        HStack(spacing: 4) {
            if let word = model.today {
                ShareLink(item: word.shareText(model.pronunciationStyle)) {
                    icon("square.and.arrow.up")
                }
                .accessibilityLabel("Share word")
                Button { showBookmark = true } label: {
                    icon(model.isSaved(word.id) ? "bookmark.fill" : "bookmark")
                }
                .accessibilityLabel("Save to list")
                pinButton
            }
            Button { showStreak = true } label: {
                Label("\(model.streak)", systemImage: "flame")
                    .frame(minWidth: 44, minHeight: 44)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            }
            .accessibilityLabel("Learning streak, \(model.streak) days")
            .accessibilityHint("Show best streak")
            .popover(isPresented: $showStreak) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Learning streak").font(.headline)
                    LabeledContent("Current", value: model.streak.counted("day"))
                    LabeledContent("Best", value: model.bestStreak.counted("day"))
                }
                .themed(palette)
                .monospacedDigit()
                .frame(minWidth: 190)
                .padding(22)
                .presentationCompactAdaptation(.popover)
            }
        }
    }

    private var pinButton: some View {
        Button(action: tapPin) {
            icon(model.isPinned ? "pin.fill" : "pin")
        }
        .foregroundStyle(model.isPinned ? palette.accent : palette.secondary)
        .accessibilityLabel("Pin word")
        .accessibilityValue(model.isPinned ? "On" : "Off")
        .accessibilityAddTraits(.isToggle)
        .accessibilityHint("Shows the word on the Lock Screen and, where available, the Dynamic Island")
    }

    /// Capped so every action stays on one row at the largest text sizes.
    private func icon(_ name: String) -> some View {
        Image(systemName: name)
            .frame(width: 44, height: 44)
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    @ViewBuilder private var learnButton: some View {
        if model.today != nil {
            Button { model.learn() } label: {
                Group {
                    if model.isLearned {
                        Label("Learned", systemImage: "checkmark")
                    } else {
                        Text("Mark as learned")
                    }
                }
                .font(.headline)
                .foregroundStyle(model.isLearned ? palette.foreground : palette.onAccent)
                .frame(maxWidth: .infinity, minHeight: 28)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.roundedRectangle(radius: 18))
            .controlSize(.large)
            .disabled(model.isLearned)
        }
    }
}

struct WordCard: View {
    let word: Word
    let style: PronunciationStyle
    var compact = false
    @ScaledMetric(relativeTo: .largeTitle) private var wordSize = 68.0

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            WordTitle(word: word.word, size: compact ? wordSize * 0.72 : wordSize)
                .fixedSize(horizontal: false, vertical: true)
            PhoneticLine(word: word, style: style)
            Text(word.definition).font(compact ? .title3 : .title2)
            Text(word.example)
                .font(.system(compact ? .body : .title3, design: .serif).italic())
                .foregroundStyle(.primary.opacity(0.8))
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 22) { sources }.fixedSize(horizontal: true, vertical: false)
                VStack(alignment: .leading, spacing: 6) { sources }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var sources: some View {
        ForEach(word.links, id: \.url) { link in
            Link(destination: link.url) {
                HStack(spacing: 5) {
                    Text(link.title)
                    Image(systemName: "arrow.up.right").font(.caption)
                }
                .font(.subheadline).frame(minHeight: 44)
            }
            .buttonStyle(.plain)
        }
    }
}

/// Shrinks a long word to fit instead of splitting it across lines.
struct WordTitle: View {
    let word: String
    let size: CGFloat
    var maxLines = 1
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let parts = word.split(separator: " ")
        let stacked = typeSize.isAccessibilitySize
        Text(stacked ? parts.joined(separator: "\n") : word)
            .font(SublexTheme.word(size))
            .minimumScaleFactor(0.3)
            .lineLimit(stacked ? parts.count : min(parts.count, maxLines))
            .accessibilityLabel(word)
    }
}

struct PhoneticLine: View {
    let word: Word
    let style: PronunciationStyle
    @Environment(\.palette) private var palette
    @Environment(\.multilineTextAlignment) private var alignment

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                pronunciation
                Text("·").foregroundStyle(palette.secondary).accessibilityHidden(true)
                tag
            }
            .fixedSize(horizontal: true, vertical: false)
            VStack(alignment: alignment == .center ? .center : .leading, spacing: 5) {
                pronunciation
                tag
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var pronunciation: some View {
        Text(verbatim: word.pronunciation(style))
            .font(.title3.weight(.medium))
            .foregroundStyle(.primary)
            .accessibilityLabel("Pronunciation, \(word.pronunciation(style))")
    }

    private var tag: some View {
        Text(word.tag).italic(!word.isCulture).font(.body).foregroundStyle(palette.secondary)
    }
}
