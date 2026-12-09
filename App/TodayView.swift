import SwiftUI

struct TodayView: View {
    @State private var knownIDs: Set<String> = []
    @State private var level: Level = .a1
    @State private var word: VocabularyWord?
    @State private var streak = 0

    var body: some View {
        NavigationStack {
            Group {
                if let word {
                    wordCard(word)
                } else {
                    ContentUnavailableView(
                        "No Words Yet",
                        systemImage: "tray",
                        description: Text("The vocabulary pack failed to load.")
                    )
                }
            }
            .navigationTitle("Word of the Day")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Label("\(streak)", systemImage: "flame.fill")
                        .foregroundStyle(.orange)
                }
            }
        }
        .onAppear(refresh)
    }

    @ViewBuilder
    private func wordCard(_ word: VocabularyWord) -> some View {
        VStack(spacing: 24) {
            Spacer()

            Text(word.hangul)
                .font(.system(size: 72, weight: .bold, design: .rounded))

            if ProgressStore.shared.showsRomanization {
                Text(word.romanization)
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }

            Text(word.meaning)
                .font(.title2)

            if let example = word.example {
                VStack(spacing: 6) {
                    Text(example.hangul)
                        .font(.title3)
                    Text(example.translation)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding()
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 16))
                .padding(.horizontal)
            }

            Spacer()

            Button {
                ProgressStore.shared.markKnown(word.id)
                refresh()
            } {
                Label("I know this word", systemImage: "checkmark.circle")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.horizontal)
            .padding(.bottom)
        }
    }

    private func refresh() {
        knownIDs = ProgressStore.shared.knownWordIDs
        level = ProgressStore.shared.level
        streak = ProgressStore.shared.streakCount
        word = DailyWordEngine.todayWord(level: level, knownIDs: knownIDs)
    }
}