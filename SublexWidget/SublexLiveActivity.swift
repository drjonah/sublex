import ActivityKit
import SwiftUI
import WidgetKit

struct SublexLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: SublexWordAttributes.self) { context in
            SublexLiveActivityLockScreenView(state: context.state)
                .activityBackgroundTint(context.state.palette.background)
                .activitySystemActionForegroundColor(context.state.palette.foreground)
                .widgetURL(URL(string: "sublex://today"))
        } dynamicIsland: { context in
            let palette = context.state.palette
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    SublexMonogram(color: palette.foreground)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.state.word)
                        .font(.system(.title2, design: .serif))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .foregroundStyle(palette.foreground)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(context.state.metaLine)
                            .font(.caption)
                            .foregroundStyle(palette.secondary)
                            .lineLimit(1)
                        Text(context.state.shortDefinition)
                            .font(.footnote)
                            .foregroundStyle(palette.foreground)
                            .lineLimit(2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4)
                }
            } compactLeading: {
                SublexMonogram(color: palette.foreground)
            } compactTrailing: {
                Text(context.state.word)
                    .font(.system(size: 14, design: .serif))
                    .foregroundStyle(palette.foreground)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    // A wider island hides the Wi-Fi and battery icons.
                    .frame(maxWidth: 52)
            } minimal: {
                SublexMonogram(color: palette.foreground)
            }
            .widgetURL(URL(string: "sublex://today"))
            .keylineTint(palette.accent)
        }
    }
}

private extension SublexWordAttributes.ContentState {
    /// Always the dark look, to match the Dynamic Island.
    var palette: Palette { (theme ?? .mono).palette(dark: true) }
}

private struct SublexMonogram: View {
    let color: Color

    var body: some View {
        Text("S")
            .font(.system(size: 16, weight: .regular, design: .serif))
            .foregroundStyle(color)
            .accessibilityLabel("Sublex")
    }
}

private struct SublexLiveActivityLockScreenView: View {
    let state: SublexWordAttributes.ContentState

    var body: some View {
        let palette = state.palette
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(state.dateLabel)
                    .font(.system(size: 11, weight: .medium))
                    .tracking(1.1)
                    .foregroundStyle(palette.secondary)
                Spacer(minLength: 8)
                if !state.isLearned {
                    Circle()
                        .fill(palette.accent)
                        .frame(width: 7, height: 7)
                        .accessibilityLabel("Unlearned")
                }
            }
            Text(state.word)
                .font(.system(size: 28, weight: .regular, design: .serif))
                .foregroundStyle(palette.foreground)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(state.metaLine)
                .font(.system(size: 13))
                .foregroundStyle(palette.secondary)
                .lineLimit(1)
            if !state.shortDefinition.isEmpty {
                Text(state.shortDefinition)
                    .font(.system(size: 14))
                    .foregroundStyle(palette.foreground)
                    .lineLimit(2)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
