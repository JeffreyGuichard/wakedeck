import WidgetKit
import SwiftUI

struct ItemEntry: TimelineEntry {
    let date: Date
    let daily: DailyItemEngine.DailyItem?
    let showsPronunciation: Bool
}

struct DailyItemWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: "DailyItem",
            intent: PackSelectionIntent.self,
            provider: ItemProvider()
        ) { entry in
            ItemEntryView(entry: entry)
        }
        .configurationDisplayName("Daily Study Item")
        .description("A new study item every day from your study pack.")
        .supportedFamilies([.accessoryRectangular, .systemSmall, .systemMedium])
    }
}

struct ItemProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> ItemEntry {
        ItemEntry(date: Date(), daily: nil, showsPronunciation: true)
    }

    func snapshot(for configuration: PackSelectionIntent,
                  in context: Context) async -> ItemEntry {
        makeEntry(packID: configuration.pack.packID)
    }

    func timeline(for configuration: PackSelectionIntent,
                  in context: Context) async -> Timeline<ItemEntry> {
        let entry = makeEntry(packID: configuration.pack.packID)
        // One item per day: request a reload at the next local midnight.
        let nextMidnight = Calendar.current.startOfDay(
            for: Calendar.current.date(byAdding: .day, value: 1, to: Date())!
        )
        return Timeline(entries: [entry], policy: .after(nextMidnight))
    }

    /// packID nil = "all packs": follow the app's active-pack selection
    /// (daily rotation across them). Otherwise pin this widget to one pack.
    private func makeEntry(packID: String?) -> ItemEntry {
        let progress = ProgressStore.shared
        let daily = DailyItemEngine.todayItem(
            level: progress.level,
            knownIDs: progress.knownItemIDs,
            activePackIDs: packID.map { [$0] } ?? progress.effectiveActivePackIDs
        )
        return ItemEntry(
            date: Date(),
            daily: daily,
            showsPronunciation: progress.showsPronunciation
        )
    }
}

struct ItemEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ItemEntry

    var body: some View {
        Group {
            if let daily = entry.daily {
                switch family {
                case .accessoryRectangular:
                    VStack(alignment: .leading, spacing: 2) {
                        Text(daily.item.term)
                            .font(.system(.headline, design: .rounded).weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text(daily.item.definition)
                            .font(.caption)
                            .lineLimit(2)
                    }
                    .widgetAccentable()
                case .systemSmall:
                    smallLayout(daily)
                default:
                    mediumLayout(daily)
                }
            } else {
                Text("Enable a study pack in the WakeDeck app")
                    .font(.caption)
            }
        }
        .containerBackground(for: .widget) {
            Color(.systemBackground)
        }
        .widgetURL(URL(string: "wakedeck://today"))
    }

    @ViewBuilder
    private func smallLayout(_ daily: DailyItemEngine.DailyItem) -> some View {
        VStack(spacing: 8) {
            Label(daily.pack.title, systemImage: daily.pack.subject.symbolName)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(daily.item.term)
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.4)
                .lineLimit(2)
                .multilineTextAlignment(.center)
            if let pronunciation = daily.item.pronunciation, entry.showsPronunciation {
                Text(pronunciation)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Text(daily.item.definition)
                .font(.footnote.weight(.medium))
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
    }

    @ViewBuilder
    private func mediumLayout(_ daily: DailyItemEngine.DailyItem) -> some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Label(daily.pack.title, systemImage: daily.pack.subject.symbolName)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(daily.item.term)
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.4)
                    .lineLimit(2)
                if let pronunciation = daily.item.pronunciation, entry.showsPronunciation {
                    Text(pronunciation)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                Text(daily.item.definition)
                    .font(.body.weight(.semibold))
                if let example = daily.item.example {
                    Text(example.text)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

#Preview("Small", as: .systemSmall) {
    DailyItemWidget()
} timeline: {
    ItemEntry(date: .now, daily: nil, showsPronunciation: true)
}