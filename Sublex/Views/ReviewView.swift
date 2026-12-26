import SwiftUI

struct ReviewView: View {
    let model: AppModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: session.progress)
                    GeometryReader { geometry in
                        SwipeCard(size: geometry.size, revealed: session.revealed, reveal: reveal, grade: grade) {
                            card(word)
                        }
                        .id(session.index)
                        .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.98)),
                                                removal: .identity))
                    }
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: session.index)
                    // Keep a card dragged up or down above the progress bar and hint.
                    .zIndex(1)
                    // Reserve the hint's space so the deck never changes height.
                    ZStack {
                        Text("Tap to reveal or swipe to rate").opacity(session.revealed ? 0 : 1)
                        Text("Swipe left for Again or right for Got it").opacity(session.revealed ? 1 : 0)
                    }
                    .font(.footnote)
                    .foregroundStyle(palette.secondary)
                    .multilineTextAlignment(.center)
                    .opacity(session.index == 0 ? 1 : 0)
                    .accessibilityHidden(true)
                } else {
                    ContentUnavailableView("No learned words", systemImage: "rectangle.on.rectangle.angled",
                                           description: Text("Mark a word as learned on Today to add it here.")
                                               .foregroundStyle(palette.secondary))
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 12)
            .padding(.bottom, 22)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(palette.grouped.ignoresSafeArea())
            .navigationTitle(session.isComplete || session.isEmpty ? "Flashcards" : session.progressLabel)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close flashcards", systemImage: "xmark") { dismiss() }
                }
            }
        }
        .themed(palette)
    }

    private func card(_ word: Word) -> some View {
        VStack(spacing: 18) {
            WordTitle(word: word.word, size: wordSize, maxLines: 2)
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
        model.completeReviewSession(session)
    }

    private var completion: some View {
        VStack(spacing: 12) {
            Spacer()
            Text("Session complete").font(.system(.largeTitle, design: .serif))
            Text(summaryText).foregroundStyle(palette.secondary)
            Spacer()
            Button("Done") { dismiss() }.modifier(FlashcardControls())
        }
        .multilineTextAlignment(.center)
    }

    private var summaryText: String {
        let retries = session.missedIDs.count
        let summary = "\(session.plannedCount.counted("word")) reviewed"
        return retries == 0 ? summary : "\(summary) · \(retries) \(retries == 1 ? "retry" : "retries")"
    }
}

/// Keep high-frequency drag updates local to the card's transforms.
private struct SwipeCard<Content: View>: View {
    let size: CGSize
    let revealed: Bool
    let reveal: () -> Void
    let grade: (FlashcardAnswer) -> Void
    @ViewBuilder let content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.palette) private var palette
    @GestureState private var drag: FlashcardDrag?
    /// `drag` can reset before the gesture's end handler runs, so keep the last value here.
    @State private var last = LastDrag()
    @State private var exitOffset: CGSize?
    @State private var exitDuration: TimeInterval = 0
    @State private var scrolls = false
    @State private var held = false

    var body: some View {
        let offset = exitOffset ?? drag?.offset ?? .zero
        let x = offset.width
        let fraction = min(1, abs(x) / max(size.width / 2, 1))
        let answer = drag?.answer(width: size.width)
        let lifted = drag != nil && exitOffset == nil && (held || drag?.phase == .moving)
        let resting = drag == nil && exitOffset == nil
        // The drag can reset just before the exit starts, so this must carry the exit's own animation.
        let settling: Animation? = exitOffset != nil ? .easeOut(duration: exitDuration) :
            resting ? .spring(duration: 0.3, bounce: 0.14) : nil

        ZStack {
            if x != 0 {
                Label(x > 0 ? "Got it" : "Again", systemImage: x > 0 ? "checkmark" : "arrow.uturn.backward")
                    .font(.headline)
                    .foregroundStyle(answer != nil || exitOffset != nil ? palette.foreground : palette.secondary)
                    .opacity(fraction)
                    .scaleEffect(reduceMotion ? 1 : 0.88 + 0.12 * fraction)
                    .frame(maxWidth: .infinity, alignment: x > 0 ? .leading : .trailing)
                    .padding(.horizontal, 12)
                    .accessibilityHidden(true)
            }
            face
                .scrollDisabled(!scrolls || lifted)
                .shadow(color: .black.opacity(lifted ? 0.12 : 0.055), radius: lifted ? 18 : 12, y: 5)
                .scaleEffect(lifted && !reduceMotion ? 1.015 : 1)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: lifted)
                .rotationEffect(.degrees(reduceMotion ? 0 : Double(x / max(size.width, 1)) * 7))
                .offset(offset)
                .animation(reduceMotion ? nil : settling, value: resting)
                .simultaneousGesture(swipe)
                .allowsHitTesting(exitOffset == nil)
                .accessibilityHidden(exitOffset != nil)
        }
        .sensoryFeedback(.selection, trigger: answer) { _, next in next != nil }
        .sensoryFeedback(.selection, trigger: held) { _, next in next }
        // A finger at rest sends no updates, so time the hold that picks up a long card.
        .task(id: drag?.phase == .waiting) {
            guard drag?.phase == .waiting else { return }
            try? await Task.sleep(for: .seconds(FlashcardDrag.holdDuration))
            if !Task.isCancelled { held = true }
        }
        .onChange(of: drag == nil) { _, ended in
            if ended { held = false }
        }
    }

    private var face: some View {
        ScrollView {
            content
                .frame(maxWidth: .infinity, minHeight: size.height)
                .contentShape(Rectangle())
                .accessibilityElement(children: .combine)
                .accessibilityHint(
                    revealed
                        ? "Choose Again or Got it from actions."
                        : "Double tap to reveal or choose a rating from actions."
                )
                .accessibilityAction { reveal() }
                .accessibilityAction(named: "Again") { grade(.again) }
                .accessibilityAction(named: "Got it") { grade(.gotIt) }
                .onGeometryChange(for: Bool.self) { [height = size.height] proxy in
                    proxy.size.height > height + 1
                } action: { scrolls = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .modifier(HiddenScrollEdges())
        .background(palette.card, in: .rect(cornerRadius: 30))
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: revealed)
    }

    private var swipe: some Gesture {
        // Screen coordinates keep the tracking independent of the card's tilt.
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .updating($drag) { value, state, _ in
                guard exitOffset == nil else { return }
                var next = state ?? FlashcardDrag(startedAt: value.time, scrolls: scrolls)
                next.update(value.translation, at: value.time)
                state = next
                last.drag = next
            }
            .onEnded { value in
                guard exitOffset == nil, var final = last.drag else { return }
                last.drag = nil
                final.update(value.translation, at: value.time)
                if final.isTap {
                    reveal()
                } else if let answer = final.answer(width: size.width) {
                    leave(final, answer: answer, velocity: value.velocity)
                }
            }
    }

    private func leave(_ drag: FlashcardDrag, answer: FlashcardAnswer, velocity: CGSize) {
        // Speed affects only the departure, never the decision to grade.
        let target = drag.exit(answer, width: size.width, velocity: velocity)
        let distance = hypot(target.width - drag.offset.width, target.height - drag.offset.height)
        let speed = max(1200, hypot(velocity.width, velocity.height))
        let duration = min(0.2, max(0.1, distance / speed))
        withAnimation(reduceMotion ? nil : .easeOut(duration: duration), completionCriteria: .removed) {
            exitDuration = duration
            exitOffset = target
        } completion: {
            grade(answer)
        }
    }
}

/// Stops iOS 26 from blurring a card that is dragged under the navigation bar.
private struct HiddenScrollEdges: ViewModifier {
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.scrollEdgeEffectHidden(true, for: .all)
        } else {
            content
        }
    }
}

private final class LastDrag {
    var drag: FlashcardDrag?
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
