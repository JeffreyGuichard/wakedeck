import WidgetKit
import SwiftUI

struct CardEntry: TimelineEntry {
    let date: Date
    let card: CardEngine.Card?
    let showsPronunciation: Bool
}

/// The one and only widget. Its content and cadence are configured globally
/// in the app's Settings (ProgressStore.widgetPackID / .widgetCadence);
/// the widget simply renders whatever the configuration says.
struct CardWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Card", provider: CardProvider()) { entry in
            CardEntryView(entry: entry)
        }
        .configurationDisplayName("WakeDeck Card")
        .description("Your study card — configure content and cadence in the app.")
        .supportedFamilies([.accessoryRectangular, .systemSmall, .systemMedium])
    }
}

struct CardProvider: TimelineProvider {
    func placeholder(in context: Context) -> CardEntry {
        CardEntry(date: Date(), card: nil, showsPronunciation: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (CardEntry) -> Void) {
        completion(makeEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CardEntry>) -> Void) {
        let entry = makeEntry()
        // Ask for a reload at the next cadence boundary (midnight or hour).
        let progress = ProgressStore.shared
        let boundary = CardEngine.nextBoundary(
            after: Date(),
            cadence: progress.widgetCadence
        )
        completion(Timeline(entries: [entry], policy: .after(boundary)))
    }

    private func makeEntry() -> CardEntry {
        let progress = ProgressStore.shared
        let card = CardEngine.currentCard(
            level: progress.level,
            knownIDs: progress.knownItemIDs,
            activePackIDs: progress.widgetActivePackIDs,
            cadence: progress.widgetCadence
        )
        return CardEntry(
            date: Date(),
            card: card,
            showsPronunciation: progress.showsPronunciation
        )
    }
}

struct CardEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CardEntry

    var body: some View {
        Group {
            if let card = entry.card {
                switch family {
                case .accessoryRectangular:
                    VStack(alignment: .leading, spacing: 2) {
                        Text(card.item.term)
                            .font(.system(.headline, design: .rounded).weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text(card.item.definition)
                            .font(.caption)
                            .lineLimit(2)
                    }
                    .widgetAccentable()
                case .systemSmall:
                    smallLayout(card)
                default:
                    mediumLayout(card)
                }
            } else {
                Text("Configure WakeDeck in the app")
                    .font(.caption)
            }
        }
        .containerBackground(for: .widget) {
            Color(.systemBackground)
        }
        .widgetURL(URL(string: "wakedeck://study"))
    }

    @ViewBuilder
    private func smallLayout(_ card: CardEngine.Card) -> some View {
        VStack(spacing: 8) {
            Label(card.pack.title, systemImage: card.pack.subject.symbolName)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(card.item.term)
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.4)
                .lineLimit(2)
                .multilineTextAlignment(.center)
            if let pronunciation = card.item.pronunciation, entry.showsPronunciation {
                Text(pronunciation)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Text(card.item.definition)
                .font(.footnote.weight(.medium))
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
    }

    @ViewBuilder
    private func mediumLayout(_ card: CardEngine.Card) -> some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Label(card.pack.title, systemImage: card.pack.subject.symbolName)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(card.item.term)
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.4)
                    .lineLimit(2)
                if let pronunciation = card.item.pronunciation, entry.showsPronunciation {
                    Text(pronunciation)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                Text(card.item.definition)
                    .font(.body.weight(.semibold))
                if let example = card.item.example {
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

#Preview("Card — Small", as: .systemSmall) {
    CardWidget()
} timeline: {
    CardEntry(date: .now, card: nil, showsPronunciation: true)
}