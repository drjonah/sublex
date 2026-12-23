import SwiftUI
import WidgetKit

struct SublexEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct SublexTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> SublexEntry {
        SublexEntry(date: Date(), snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (SublexEntry) -> Void) {
        completion(SublexEntry(date: Date(), snapshot: currentSnapshot()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SublexEntry>) -> Void) {
        let now = Date()
        let snapshots = WidgetSnapshotStore.shared.timeline()
        var entries = [SublexEntry(date: now, snapshot: currentSnapshot(in: snapshots, now: now))]
        entries += snapshots.filter { $0.updatedAt > now }.map {
            SublexEntry(date: $0.updatedAt, snapshot: $0)
        }
        completion(Timeline(entries: entries, policy: .never))
    }

    private func currentSnapshot(in snapshots: [WidgetSnapshot] = WidgetSnapshotStore.shared.timeline(),
                                 now: Date = Date()) -> WidgetSnapshot {
        snapshots.last { $0.updatedAt <= now } ?? snapshots.first ?? .placeholder
    }
}

struct SublexHomeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SublexHomeWidget", provider: SublexTimelineProvider()) { entry in
            SublexWidgetView(entry: entry)
        }
        .configurationDisplayName("Sublex")
        .description("Today's word, at a glance.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct SublexWidgetView: View {
    var entry: SublexEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let snapshot = entry.snapshot
        VStack(alignment: .leading, spacing: family == .systemSmall ? 6 : 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("TODAY'S WORD")
                    .font(.system(size: 11, weight: .medium))
                    .tracking(1.1)
                    .foregroundStyle(secondary)
                Spacer(minLength: 8)
                if !snapshot.isLearned {
                    Circle()
                        .fill(secondary.opacity(0.55))
                        .frame(width: 8, height: 8)
                        .accessibilityLabel("Unlearned")
                }
            }
            Text(snapshot.word)
                .font(.system(size: family == .systemSmall ? 28 : 40, weight: .regular, design: .serif))
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .foregroundStyle(foreground)
            if !snapshot.partOfSpeech.isEmpty {
                Text(snapshot.partOfSpeech)
                    .font(.system(size: family == .systemSmall ? 12 : 14, design: .serif))
                    .italic(snapshot.partOfSpeech != "CULTURE")
                    .tracking(snapshot.partOfSpeech == "CULTURE" ? 1.2 : 0)
                    .foregroundStyle(secondary)
            }
            if snapshot.showsDefinition {
                Text(snapshot.definition)
                    .font(.system(size: family == .systemSmall ? 12 : 16))
                    .foregroundStyle(foreground)
                    .lineLimit(family == .systemSmall ? 3 : 4)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .containerBackground(for: .widget) { background }
        .widgetURL(URL(string: "sublex://today"))
    }

    private var background: Color { colorScheme == .dark ? .black : .white }
    private var foreground: Color { colorScheme == .dark ? .white : .black }
    private var secondary: Color { .gray }
}

struct SublexLockScreenWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SublexLockScreenWidget", provider: SublexTimelineProvider()) { entry in
            SublexLockScreenView(entry: entry)
        }
        .configurationDisplayName("Sublex")
        .description("Today's word on the Lock Screen.")
        .supportedFamilies([.accessoryRectangular, .accessoryInline])
    }
}

struct SublexLockScreenView: View {
    var entry: SublexEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            switch family {
            case .accessoryInline:
                Text(entry.snapshot.lockScreenInlineText)
            default:
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.snapshot.lockScreenWord)
                        .font(.system(.headline, design: .serif))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if entry.snapshot.showsDefinition {
                        Text(entry.snapshot.lockScreenDefinition)
                            .font(.caption)
                            .lineLimit(2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .containerBackground(for: .widget) { Color.clear }
        .widgetURL(URL(string: "sublex://today"))
    }
}
