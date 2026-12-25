import ActivityKit
import SwiftUI
import WidgetKit

struct SublexLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: SublexWordAttributes.self) { context in
            SublexLiveActivityLockScreenView(state: context.state)
                .activityBackgroundTint(Color.black)
                .activitySystemActionForegroundColor(Color.white)
                .widgetURL(URL(string: "sublex://today"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    SublexMonogram()
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.state.word)
                        .font(.system(.title2, design: .serif))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .foregroundStyle(.white)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(context.state.metaLine)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.72))
                            .lineLimit(1)
                        Text(context.state.shortDefinition)
                            .font(.footnote)
                            .foregroundStyle(.white)
                            .lineLimit(2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4)
                }
            } compactLeading: {
                SublexMonogram()
            } compactTrailing: {
                Text(context.state.word)
                    .font(.system(size: 14, design: .serif))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    // A wider island hides the Wi-Fi and battery icons.
                    .frame(maxWidth: 52)
            } minimal: {
                SublexMonogram()
            }
            .widgetURL(URL(string: "sublex://today"))
            .keylineTint(.white)
        }
    }
}

private struct SublexMonogram: View {
    var body: some View {
        Text("S")
            .font(.system(size: 16, weight: .regular, design: .serif))
            .foregroundStyle(.white)
            .accessibilityLabel("Sublex")
    }
}

private struct SublexLiveActivityLockScreenView: View {
    let state: SublexWordAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(state.dateLabel)
                    .font(.system(size: 11, weight: .medium))
                    .tracking(1.1)
                    .foregroundStyle(.white.opacity(0.55))
                Spacer(minLength: 8)
                if !state.isLearned {
                    Circle()
                        .fill(Color.white.opacity(0.55))
                        .frame(width: 7, height: 7)
                        .accessibilityLabel("Unlearned")
                }
            }
            Text(state.word)
                .font(.system(size: 28, weight: .regular, design: .serif))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(state.metaLine)
                .font(.system(size: 13))
                .foregroundStyle(.white.opacity(0.72))
                .lineLimit(1)
            if !state.shortDefinition.isEmpty {
                Text(state.shortDefinition)
                    .font(.system(size: 14))
                    .foregroundStyle(.white)
                    .lineLimit(2)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
