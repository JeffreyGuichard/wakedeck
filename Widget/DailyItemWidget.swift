import WidgetKit
import SwiftUI

/// Which widget instance this entry feeds. Both variants render the SAME
/// daily item (computed by DailyItemEngine from the active packs), so the
/// word widget and the example widget never disagree.
enum WidgetVariant {
    case word       // term + definition
    case example    // the term used in a sentence
}

struct ItemEntry: TimelineEntry {
    let date: Date
    let daily: DailyItemEngine.DailyItem?
    let showsPronunciation: Bool
    let variant: WidgetVariant
}

/// Primary widget: today's word and meaning.
struct DailyWordWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DailyWord", provider: ItemProvider(variant: .word)) { entry in
            ItemEntryView(entry: entry)
        }
        .configurationDisplayName("Daily Word")
        .description("Today's study item: the word and its meaning.")
        .supportedFamilies([.accessoryRectangular, .systemSmall, .systemMedium])
    }
}

/// Companion widget: today's word used in a sentence.
struct DailyExampleWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DailyExample", provider: ItemProvider(variant: .example)) { entry in
            ItemEntryView(entry: entry)
        }
        .configurationDisplayName("Daily Example")
        .description("Today's word, used in a sentence. Pair it with the Daily Word widget.")
        .supportedFamilies([.accessoryRectangular, .systemSmall, .systemMedium])
    }
}

struct ItemProvider: TimelineProvider {
    let variant: WidgetVariant

    func placeholder(in context: Context) -> ItemEntry {
        ItemEntry(date: Date(), daily: nil, showsPronunciation: true, variant: variant)
    }

    func getSnapshot(in context: Context, completion: @escaping (ItemEntry) -> Void) {
        completion(makeEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ItemEntry>) -> Void) {
        let entry = makeEntry()
        // One item per day: request a reload at the next local midnight.
        let nextMidnight = Calendar.current.startOfDay(
            for: Calendar.current.date(byAdding: .day, value: 1, to: Date())!
        )
        completion(Timeline(entries: [entry], policy: .after(nextMidnight)))
    }

    private func makeEntry() -> ItemEntry {
        let progress = ProgressStore.shared
        // One active word globally: rotate across the user's enabled packs.
        let daily = DailyItemEngine.todayItem(
            level: progress.level,
            knownIDs: progress.knownItemIDs,
            activePackIDs: progress.effectiveActivePackIDs
        )
        return ItemEntry(
            date: Date(),
            daily: daily,
            showsPronunciation: progress.showsPronunciation,
            variant: variant
        )
    }
}

struct ItemEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ItemEntry

    var body: some View {
        Group {
            switch entry.variant {
            case .word:
                wordContent
            case .example:
                exampleContent
            }
        }
        .containerBackground(for: .widget) {
            Color(.systemBackground)
        }
        .widgetURL(URL(string: "wakedeck://today"))
    }

    // MARK: Word variant

    @ViewBuilder
    private var wordContent: some View {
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
                smallWordLayout(daily)
            default:
                mediumWordLayout(daily)
            }
        } else {
            Text("Enable a study pack in the WakeDeck app")
                .font(.caption)
        }
    }

    @ViewBuilder
    private func smallWordLayout(_ daily: DailyItemEngine.DailyItem) -> some View {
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
    private func mediumWordLayout(_ daily: DailyItemEngine.DailyItem) -> some View {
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
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: Example variant

    @ViewBuilder
    private var exampleContent: some View {
        if let daily = entry.daily {
            switch family {
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 2) {
                    if let example = daily.item.example {
                        Text(example.text)
                            .font(.system(.callout, design: .rounded).weight(.medium))
                            .lineLimit(2)
                        if let translation = example.translation {
                            Text(translation)
                                .font(.caption2)
                                .lineLimit(1)
                        }
                    } else {
                        Text(daily.item.term)
                            .font(.system(.callout, design: .rounded).weight(.medium))
                            .lineLimit(1)
                        Text("No example today")
                            .font(.caption2)
                    }
                }
                .widgetAccentable()
            case .systemSmall:
                smallExampleLayout(daily)
            default:
                mediumExampleLayout(daily)
            }
        } else {
            Text("Enable a study pack in the WakeDeck app")
                .font(.caption)
        }
    }

    @ViewBuilder
    private func smallExampleLayout(_ daily: DailyItemEngine.DailyItem) -> some View {
        VStack(spacing: 8) {
            Label(daily.pack.title, systemImage: daily.pack.subject.symbolName)
                .font(.caption2)
                .foregroundStyle(.secondary)
            if let example = daily.item.example {
                Text(example.text)
                    .font(.system(size: 20, weight: .semibold, design: .rounded))
                    .minimumScaleFactor(0.5)
                    .lineLimit(4)
                    .multilineTextAlignment(.center)
                Spacer(minLength: 0)
                if let translation = example.translation {
                    Text(translation)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
            } else {
                Spacer()
                Text(daily.item.term)
                    .font(.system(size: 24, weight: .semibold, design: .rounded))
                    .minimumScaleFactor(0.5)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                Text("No example today")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }
        }
    }

    @ViewBuilder
    private func mediumExampleLayout(_ daily: DailyItemEngine.DailyItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(daily.pack.title, systemImage: daily.pack.subject.symbolName)
                .font(.caption2)
                .foregroundStyle(.secondary)
            if let example = daily.item.example {
                Text(example.text)
                    .font(.title3.weight(.semibold))
                    .lineLimit(3)
                Spacer(minLength: 0)
                if let translation = example.translation {
                    Text(translation)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            } else {
                Text(daily.item.term)
                    .font(.title3.weight(.semibold))
                Spacer(minLength: 0)
                Text("No example today")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview("Word — Small", as: .systemSmall) {
    DailyWordWidget()
} timeline: {
    ItemEntry(date: .now, daily: nil, showsPronunciation: true, variant: .word)
}

#Preview("Example — Small", as: .systemSmall) {
    DailyExampleWidget()
} timeline: {
    ItemEntry(date: .now, daily: nil, showsPronunciation: true, variant: .example)
}