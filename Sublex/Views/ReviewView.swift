import SwiftUI

struct ReviewView: View {
    @ObservedObject var model: AppModel
    @EnvironmentObject private var speech: PronunciationService
    @Environment(\.dismiss) private var dismiss
    @State private var session: ReviewSession
    @State private var records: [String: ReviewRecord]

    init(model: AppModel) {
        self.model = model
        _session = State(initialValue: model.makeReviewSession())
        _records = State(initialValue: model.reviewRecords)
    }

    var body: some View {
        ZStack {
            SublexTheme.background.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                if session.isEmpty {
                    emptyState
                } else if session.isComplete {
                    completion
                } else if let id = session.currentID, let word = model.words[id] {
                    card(word)
                }
            }
            .padding(.horizontal, SublexTheme.margin)
            .padding(.bottom, 24)
        }
    }

    private var topBar: some View {
        VStack(spacing: 12) {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(SublexTheme.body(16))
                        .foregroundStyle(SublexTheme.foreground)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close review")
                Spacer()
                if !session.isEmpty {
                    Text(session.progressLabel)
                        .font(SublexTheme.body(14))
                        .foregroundStyle(SublexTheme.secondary)
                }
                Spacer()
                Color.clear.frame(width: 32, height: 32)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Rectangle().fill(SublexTheme.hairline)
                    Rectangle()
                        .fill(SublexTheme.foreground)
                        .frame(width: geo.size.width * session.progress)
                }
            }
            .frame(height: SublexTheme.hairlineWidth)
        }
        .padding(.top, 12)
    }

    private func card(_ word: Word) -> some View {
        VStack(spacing: 0) {
            Spacer()
            VStack(spacing: 16) {
                Text(word.word)
                    .font(SublexTheme.word(52))
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .foregroundStyle(SublexTheme.foreground)
                PhoneticLine(word: word, onSpeak: { speech.speak(word: word.word) }, size: 17)
                if session.revealed {
                    Text(word.definition)
                        .font(SublexTheme.body(20))
                        .foregroundStyle(SublexTheme.foreground)
                        .multilineTextAlignment(.center)
                        .transition(.opacity)
                    Text(word.example)
                        .font(SublexTheme.serif(18, italic: true))
                        .foregroundStyle(SublexTheme.foreground.opacity(0.75))
                        .multilineTextAlignment(.center)
                        .transition(.opacity)
                } else {
                    Text("Reveal definition")
                        .font(SublexTheme.body(15))
                        .foregroundStyle(SublexTheme.secondary)
                        .padding(.top, 8)
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(.easeInOut(duration: 0.22)) { session.reveal() }
            }
            Spacer()
            if session.revealed {
                HStack(spacing: 12) {
                    reviewButton("Forgot", filled: false) {
                        session.forgot(records: &records)
                        model.saveReviewRecords(records)
                    }
                    reviewButton("Got it", filled: true) {
                        session.gotIt(records: &records, now: model.date)
                        model.saveReviewRecords(records)
                    }
                }
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.22), value: session.revealed)
        .animation(.easeInOut(duration: 0.22), value: session.currentID)
    }

    private func reviewButton(_ title: String, filled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(SublexTheme.label(17, weight: .medium))
                .frame(maxWidth: .infinity, minHeight: 52)
                .foregroundStyle(filled ? SublexTheme.background : SublexTheme.foreground)
                .background(filled ? SublexTheme.foreground : Color.clear, in: RoundedRectangle(cornerRadius: SublexTheme.controlRadius))
                .overlay(
                    RoundedRectangle(cornerRadius: SublexTheme.controlRadius)
                        .stroke(SublexTheme.foreground, lineWidth: filled ? 0 : SublexTheme.hairlineWidth)
                )
        }
        .buttonStyle(.plain)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Spacer()
            Text("No learned words yet.")
                .font(SublexTheme.title(28))
                .foregroundStyle(SublexTheme.foreground)
                .multilineTextAlignment(.center)
            Text("Words you mark learned on Today will show up here.")
                .font(SublexTheme.body(16))
                .foregroundStyle(SublexTheme.secondary)
                .multilineTextAlignment(.center)
            Spacer()
        }
    }

    private var completion: some View {
        VStack(spacing: 12) {
            Spacer()
            Text("Reviewed")
                .font(SublexTheme.title(34))
                .foregroundStyle(SublexTheme.foreground)
            Text(summaryText)
                .font(SublexTheme.body(16))
                .foregroundStyle(SublexTheme.secondary)
                .multilineTextAlignment(.center)
            Spacer()
            Button { dismiss() } label: {
                Text("Done")
                    .font(SublexTheme.label(17, weight: .medium))
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .foregroundStyle(SublexTheme.background)
                    .background(SublexTheme.foreground, in: RoundedRectangle(cornerRadius: SublexTheme.controlRadius))
            }
            .buttonStyle(.plain)
        }
    }

    private var summaryText: String {
        let missed = session.missedIDs.count
        if missed == 0 {
            return "You went through \(session.plannedCount) word\(session.plannedCount == 1 ? "" : "s")."
        }
        return "You went through \(session.plannedCount) word\(session.plannedCount == 1 ? "" : "s"). \(missed) to revisit."
    }
}
