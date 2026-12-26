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
        let snapshots = WidgetSnapshotStore().timeline()
        var entries = [SublexEntry(date: now, snapshot: currentSnapshot(in: snapshots, now: now))]
        entries += snapshots.filter { $0.updatedAt > now }.map {
            SublexEntry(date: $0.updatedAt, snapshot: $0)
        }
        completion(Timeline(entries: entries, policy: .never))
    }

    private func currentSnapshot(in snapshots: [WidgetSnapshot] = WidgetSnapshotStore().timeline(),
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
    @Environment(\.showsWidgetContainerBackground) private var showsBackground

    var body: some View {
        let palette = entry.snapshot.palette(systemIsDark: colorScheme == .dark, showsBackground: showsBackground)
        WidgetWordView(snapshot: entry.snapshot, palette: palette, isSmall: family == .systemSmall)
            .containerBackground(for: .widget) { palette.background }
            .widgetURL(URL(string: "sublex://today"))
    }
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
                Text(entry.snapshot.word)
            default:
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.snapshot.word)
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
