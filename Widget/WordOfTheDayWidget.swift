import WidgetKit
import SwiftUI

struct WordEntry: TimelineEntry {
    let date: Date
    let word: VocabularyWord?
    let showsRomanization: Bool
}

struct WordOfTheDayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WordOfTheDay", provider: WordProvider()) { entry in
            WordEntryView(entry: entry)
        }
        .configurationDisplayName("Word of the Day")
        .description("A new Korean word every day, right on your lock screen.")
        .supportedFamilies([.accessoryRectangular, .systemSmall, .systemMedium])
    }
}

struct WordProvider: TimelineProvider {
    func placeholder(in context: Context) -> WordEntry {
        WordEntry(
            date: Date(),
            word: VocabularyWord(
                id: "placeholder",
                hangul: "사과",
                romanization: "sagwa",
                meaning: "apple",
                level: .a1,
                example: nil
            ),
            showsRomanization: true
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (WordEntry) -> Void) {
        completion(makeEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WordEntry>) -> Void) {
        let entry = makeEntry()
        // One word per day: request a reload at the next local midnight.
        let nextMidnight = Calendar.current.startOfDay(for: Calendar.current.date(byAdding: .day, value: 1, to: Date())!)
        completion(Timeline(entries: [entry], policy: .after(nextMidnight)))
    }

    private func makeEntry() -> WordEntry {
        let progress = ProgressStore.shared
        let word = DailyWordEngine.todayWord(
            level: progress.level,
            knownIDs: progress.knownWordIDs
        )
        return WordEntry(
            date: Date(),
            word: word,
            showsRomanization: progress.showsRomanization
        )
    }
}

struct WordEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: WordEntry

    var body: some View {
        Group {
            if let word = entry.word {
                switch family {
                case .accessoryRectangular:
                    VStack(alignment: .leading, spacing: 2) {
                        Text(word.hangul)
                            .font(.system(.title2, design: .rounded).weight(.bold))
                        if entry.showsRomanization {
                            Text(word.romanization)
                                .font(.caption2)
                        }
                        Text(word.meaning)
                            .font(.caption)
                    }
                    .widgetAccentable()
                case .systemSmall:
                    VStack(spacing: 8) {
                        Text(word.hangul)
                            .font(.system(size: 44, weight: .bold, design: .rounded))
                            .minimumScaleFactor(0.5)
                            .lineLimit(1)
                        if entry.showsRomanization {
                            Text(word.romanization)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Text(word.meaning)
                            .font(.subheadline.weight(.medium))
                            .multilineTextAlignment(.center)
                    }
                default: // medium
                    HStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(word.hangul)
                                .font(.system(size: 40, weight: .bold, design: .rounded))
                                .minimumScaleFactor(0.5)
                                .lineLimit(1)
                            if entry.showsRomanization {
                                Text(word.romanization)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Divider()
                        VStack(alignment: .leading, spacing: 6) {
                            Text(word.meaning)
                                .font(.body.weight(.semibold))
                            if let example = word.example {
                                Text(example.hangul)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            } else {
                Text("Add the widget to see your daily Korean word")
                    .font(.caption)
            }
        }
        .containerBackground(for: .widget) {
            Color(.systemBackground)
        }
        .widgetURL(URL(string: "hangullockscreen://today"))
    }
}

#Preview("Small", as: .systemSmall) {
    WordOfTheDayWidget()
} timeline: {
    WordEntry(date: .now, word: nil, showsRomanization: true)
}