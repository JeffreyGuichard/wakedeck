import WidgetKit
import SwiftUI

struct CardEntry: TimelineEntry {
    let date: Date
    let card: CardEngine.Card?
    let showsPronunciation: Bool
    /// Tap-to-reveal is on for this card.
    let revealsEnabled: Bool
    /// The answer for THIS entry's card+slot has been revealed (hides
    /// automatically on a new slot or after Next).
    let revealed: Bool
}

/// The one and only widget. Its content and cadence are configured globally
/// in the app's Settings (ProgressStore.widgetPackID / .widgetCadence);
/// the widget simply renders whatever the configuration says.
struct CardWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetKind.card, provider: CardProvider()) { entry in
            CardEntryView(entry: entry)
        }
        .configurationDisplayName("WakeDeck Card")
        .description("Your study card — configure content and cadence in the app.")
        .supportedFamilies([.accessoryRectangular, .systemSmall, .systemMedium])
    }
}

struct CardProvider: TimelineProvider {
    func placeholder(in context: Context) -> CardEntry {
        CardEntry(date: Date(), card: nil, showsPronunciation: true,
                  revealsEnabled: false, revealed: false)
    }

    func getSnapshot(in context: Context, completion: @escaping (CardEntry) -> Void) {
        completion(makeEntry(at: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CardEntry>) -> Void) {
        completion(buildTimeline())
    }

    /// Batched timeline: a "now" entry plus 12 pre-computed future entries
    /// (see TimelineScheduler). WidgetKit renders each dated entry locally,
    /// so fast cadences don't need a provider reload per slot. The next
    /// batch is requested when the penultimate entry is due, keeping the
    /// final entry as a buffer if iOS defers the reload.
    private func buildTimeline() -> Timeline<CardEntry> {
        let now = Date()
        let cadence = ProgressStore.shared.widgetCadence

        var entries = [makeEntry(at: now)]
        let boundaries = TimelineScheduler.upcomingBoundaries(from: now, cadence: cadence)
        entries.append(contentsOf: boundaries.map { makeEntry(at: $0) })

        let policyDate = TimelineScheduler.reloadRequestDate(entryDates: entries.map(\.date))
            ?? TimelineScheduler.endOfDay(from: now)
        return Timeline(entries: entries, policy: .after(policyDate))
    }

    private func makeEntry(at date: Date) -> CardEntry {
        let progress = ProgressStore.shared
        let cadence = progress.widgetCadence
        let slot = CardEngine.slotIndex(for: date, cadence: cadence)

        // Manual Next taps apply within their own day; future-day entries
        // (daily batches cross midnight) start fresh.
        let today = CardEngine.dayIndex(for: Date())
        let entryDay = CardEngine.dayIndex(for: date)
        let advance = entryDay == today
            ? progress.currentManualAdvance(day: today)
            : 0

        let card = CardEngine.currentCard(
            date: date,
            level: progress.level,
            knownIDs: progress.knownItemIDs,
            activePackIDs: progress.widgetActivePackIDs,
            cadence: cadence,
            manualAdvance: advance
        )
        let revealed = card.map { progress.isRevealed(cardID: $0.item.id, slot: slot) } ?? false

        return CardEntry(
            date: date,
            card: card,
            showsPronunciation: progress.showsPronunciation,
            revealsEnabled: progress.revealsEnabled,
            revealed: revealed
        )
    }
}

struct CardEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CardEntry

    /// True when the meaning should be visible on this entry.
    private var answerVisible: Bool {
        !entry.revealsEnabled || entry.revealed
    }

    var body: some View {
        Group {
            if let card = entry.card {
                switch family {
                case .accessoryRectangular:
                    rectLayout(card)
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

    // MARK: Actions

    @ViewBuilder
    private func actionButtons(compact: Bool) -> some View {
        HStack(spacing: compact ? 6 : 8) {
            if entry.revealsEnabled && !entry.revealed {
                Button(intent: RevealCardIntent()) {
                    if compact {
                        Image(systemName: "eye")
                    } else {
                        Label("Reveal", systemImage: "eye")
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(compact ? .mini : .small)
            }
            Button(intent: AdvanceCardIntent()) {
                if compact {
                    Image(systemName: "arrow.right")
                } else {
                    Label("Next", systemImage: "arrow.right")
                }
            }
            .buttonStyle(.bordered)
            .controlSize(compact ? .mini : .small)
        }
    }

    /// Lock screen: tiny surface — term gets the space, one line of
    /// definition, icon-only buttons. No accent tint (it washes out on
    /// most wallpapers); the system's own lock screen dimming still
    /// applies on top of whatever we draw.
    @ViewBuilder
    private func rectLayout(_ card: CardEngine.Card) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            // Fill the slot: the system pads the widget for us, so lead
            // with a larger term and a readable definition line.
            Text(card.item.term)
                .font(.system(.title2, design: .rounded).weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            if answerVisible {
                Text(card.item.definition)
                    .font(.subheadline)
                    .lineLimit(1)
            }
            actionButtons(compact: true)
        }
    }

    @ViewBuilder
    private func smallLayout(_ card: CardEngine.Card) -> some View {
        VStack(spacing: 6) {
            Label(card.pack.title, systemImage: card.pack.subject.symbolName)
                .font(.caption2)
                .foregroundStyle(.secondary)
            // The term is the point: give it room before anything else.
            Text(card.item.term)
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.5)
                .lineLimit(2)
                .multilineTextAlignment(.center)
            if answerVisible {
                if let pronunciation = card.item.pronunciation, entry.showsPronunciation {
                    Text(pronunciation)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Text(card.item.definition)
                    .font(.footnote.weight(.medium))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            actionButtons(compact: false)
        }
    }

    @ViewBuilder
    private func mediumLayout(_ card: CardEngine.Card) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Label(card.pack.title, systemImage: card.pack.subject.symbolName)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(card.item.term)
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .minimumScaleFactor(0.4)
                        .lineLimit(2)
                }
                Divider()
                VStack(alignment: .leading, spacing: 6) {
                    if answerVisible {
                        if let pronunciation = card.item.pronunciation, entry.showsPronunciation {
                            Text(pronunciation)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Text(card.item.definition)
                            .font(.body.weight(.semibold))
                        if let example = card.item.example {
                            Text(example.text)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    } else {
                        Text("Tap Reveal when you've recalled the meaning")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            actionButtons(compact: false)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }
}

#Preview("Card — Small", as: .systemSmall) {
    CardWidget()
} timeline: {
    CardEntry(date: .now, card: nil, showsPronunciation: true,
              revealsEnabled: false, revealed: false)
}