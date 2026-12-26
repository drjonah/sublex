import SwiftUI

/// The Home Screen widget's content. The Theme screen shows it as a live preview.
struct WidgetWordView: View {
    let snapshot: WidgetSnapshot
    let palette: Palette
    let isSmall: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: isSmall ? 6 : 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("TODAY'S WORD")
                    .font(.system(size: 11, weight: .medium))
                    .tracking(1.1)
                    .foregroundStyle(palette.secondary)
                Spacer(minLength: 8)
                if !snapshot.isLearned {
                    Circle()
                        .fill(palette.accent)
                        .frame(width: 8, height: 8)
                        .accessibilityLabel("Unlearned")
                }
            }
            Text(snapshot.word)
                .font(.system(size: isSmall ? 28 : 40, weight: .regular, design: .serif))
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .foregroundStyle(palette.foreground)
            if !snapshot.partOfSpeech.isEmpty {
                Text(snapshot.partOfSpeech)
                    .font(.system(size: isSmall ? 12 : 14, design: .serif))
                    .italic(snapshot.partOfSpeech != "CULTURE")
                    .tracking(snapshot.partOfSpeech == "CULTURE" ? 1.2 : 0)
                    .foregroundStyle(palette.secondary)
            }
            if snapshot.showsDefinition {
                Text(snapshot.definition)
                    .font(.system(size: isSmall ? 12 : 16))
                    .foregroundStyle(palette.foreground)
                    .lineLimit(isSmall ? 3 : 4)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
