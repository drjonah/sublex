import SwiftUI

struct ReviewView: View {
    let model: AppModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .largeTitle) private var wordSize = 52.0
    @State private var session: ReviewSession
    @State private var records: [String: ReviewRecord]

    init(model: AppModel) {
        self.model = model
        var session = model.makeReviewSession()
        #if DEBUG
        if DemoSeed.wantsReview && DemoSeed.arguments.contains("-revealed") { session.reveal() }
        #endif
        _session = State(initialValue: session)
        _records = State(initialValue: model.reviewRecords)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                if session.isComplete {
                    completion
                } else if let id = session.currentID, let word = model.words[id] {
                    ProgressView(value: session.progress)
                        .tint(SublexTheme.foreground)
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: session.progress)
                    GeometryReader { geometry in
                        SwipeCard(width: geometry.size.width, grade: grade) {
                            card(word, height: geometry.size.height)
                        }
                        .id(session.index)
                        .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.98)),
                                                removal: .identity))
                    }
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: session.index)
                    // Reserve the hint's space so the deck never changes height.
                    ZStack {
                        Text("Tap to reveal or swipe to rate").opacity(session.revealed ? 0 : 1)
                        Text("Swipe left for Again or right for Got it").opacity(session.revealed ? 1 : 0)
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .opacity(session.index == 0 ? 1 : 0)
                    .accessibilityHidden(true)
                } else {
                    ContentUnavailableView("No learned words", systemImage: "rectangle.on.rectangle.angled",
                                           description: Text("Mark a word as learned on Today to add it here."))
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 12)
            .padding(.bottom, 22)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle(session.isComplete || session.isEmpty ? "Flashcards" : session.progressLabel)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close flashcards", systemImage: "xmark") { dismiss() }
                }
            }
        }
        .tint(SublexTheme.foreground)
    }

    private func card(_ word: Word, height: CGFloat) -> some View {
        ScrollView {
            VStack(spacing: 18) {
                Text(word.word)
                    .font(SublexTheme.word(wordSize))
                    .minimumScaleFactor(0.5)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                PhoneticLine(word: word, style: model.pronunciationStyle)
                if session.revealed {
                    Divider().frame(maxWidth: 48).padding(.vertical, 4)
                    Text(word.definition).font(.title3)
                    Text(word.example)
                        .font(.system(.body, design: .serif).italic())
                        .foregroundStyle(.primary.opacity(0.78))
                }
            }
            .multilineTextAlignment(.center)
            .padding(24)
            .frame(maxWidth: .infinity, minHeight: height)
            .contentShape(Rectangle())
            .onTapGesture { reveal() }
            .accessibilityElement(children: .combine)
            .accessibilityHint(
                session.revealed
                    ? "Choose Again or Got it from actions."
                    : "Double tap to reveal or choose a rating from actions."
            )
            .accessibilityAction { reveal() }
            .accessibilityAction(named: "Again") { grade(.again) }
            .accessibilityAction(named: "Got it") { grade(.gotIt) }
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 30))
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: session.revealed)
    }

    private func reveal() {
        guard !session.revealed else { return }
        session.reveal()
    }

    private func grade(_ answer: FlashcardAnswer) {
        switch answer {
        case .again: session.forgot(records: &records)
        case .gotIt: session.gotIt(records: &records, now: Date())
        }
        model.saveReviewRecords(records)
        if session.isComplete {
            model.completeReviewSession(session)
        }
    }

    private var completion: some View {
        VStack(spacing: 12) {
            Spacer()
            Text("Session complete").font(.system(.largeTitle, design: .serif))
            Text(summaryText).foregroundStyle(.secondary)
            Spacer()
            Button("Done") { dismiss() }.modifier(FlashcardControls())
        }
        .multilineTextAlignment(.center)
    }

    private var summaryText: String {
        let count = session.plannedCount
        let retries = session.missedIDs.count
        let summary = "\(count) word\(count == 1 ? "" : "s") reviewed"
        return retries == 0 ? summary : "\(summary) · \(retries) \(retries == 1 ? "retry" : "retries")"
    }
}

/// Keep high-frequency drag updates local to the card's transforms.
private struct SwipeCard<Content: View>: View {
    let width: CGFloat
    let grade: (FlashcardAnswer) -> Void
    @ViewBuilder let content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var drag: FlashcardDrag?
    @State private var exitOffset: CGFloat?

    var body: some View {
        let x = exitOffset ?? drag?.offset ?? 0
        let fraction = min(1, abs(x) / max(width / 2, 1))
        let answer = drag?.answer(width: width)
        let lifted = drag != nil && exitOffset == nil
        let resting = drag == nil && exitOffset == nil

        ZStack {
            if x != 0 {
                Label(x > 0 ? "Got it" : "Again", systemImage: x > 0 ? "checkmark" : "arrow.uturn.backward")
                    .font(.headline)
                    .foregroundStyle(answer != nil || exitOffset != nil ? .primary : .secondary)
                    .opacity(fraction)
                    .scaleEffect(reduceMotion ? 1 : 0.88 + 0.12 * fraction)
                    .frame(maxWidth: .infinity, alignment: x > 0 ? .leading : .trailing)
                    .padding(.horizontal, 12)
                    .accessibilityHidden(true)
            }
            content
                .shadow(color: .black.opacity(lifted ? 0.12 : 0.055), radius: lifted ? 18 : 12, y: 5)
                .scaleEffect(lifted && !reduceMotion ? 1.015 : 1)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: lifted)
                .rotationEffect(.degrees(reduceMotion ? 0 : Double(x / max(width, 1)) * 7))
                .offset(x: x)
                .animation(resting && !reduceMotion ? .spring(duration: 0.3, bounce: 0.14) : nil, value: resting)
                .simultaneousGesture(swipe)
                .allowsHitTesting(exitOffset == nil)
                .accessibilityHidden(exitOffset != nil)
        }
        .sensoryFeedback(.selection, trigger: answer) { _, next in next != nil }
    }

    private var swipe: some Gesture {
        // Screen coordinates keep the tracking independent of the card's tilt.
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .updating($drag) { value, state, _ in
                guard exitOffset == nil else { return }
                if state == nil { state = FlashcardDrag() }
                state?.update(value.translation)
            }
            .onEnded { value in
                guard exitOffset == nil else { return }
                var final = drag ?? FlashcardDrag()
                final.update(value.translation)
                guard let answer = final.answer(width: width) else { return }

                // Speed affects only the departure, never the decision to grade.
                let direction: CGFloat = answer == .gotIt ? 1 : -1
                let target = direction * (width + 80)
                let speed = max(1200, direction * value.velocity.width)
                let duration = min(0.2, max(0.1, abs(target - final.offset) / speed))
                withAnimation(reduceMotion ? nil : .easeOut(duration: duration), completionCriteria: .removed) {
                    exitOffset = target
                } completion: {
                    grade(answer)
                }
            }
    }
}

private struct FlashcardControls: ViewModifier {
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.buttonStyle(.glass).controlSize(.large).foregroundStyle(.primary)
        } else {
            content.buttonStyle(.bordered).controlSize(.large).foregroundStyle(.primary)
        }
    }
}
