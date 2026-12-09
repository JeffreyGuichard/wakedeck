import SwiftUI

struct TodayView: View {
    @State private var daily: DailyItemEngine.DailyItem?
    @State private var streak = 0

    var body: some View {
        NavigationStack {
            Group {
                if let daily {
                    itemCard(daily)
                } else {
                    ContentUnavailableView(
                        "Nothing to Study",
                        systemImage: "tray",
                        description: Text("Enable a study pack in Settings to get started.")
                    )
                }
            }
            .navigationTitle("Today")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Label("\(streak)", systemImage: "flame.fill")
                        .foregroundStyle(.orange)
                }
            }
        }
        .onAppear { refresh() }
    }

    @ViewBuilder
    private func itemCard(_ daily: DailyItemEngine.DailyItem) -> some View {
        let item = daily.item
        VStack(spacing: 20) {
            Label(daily.pack.title, systemImage: daily.pack.subject.symbolName)
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.top)

            Text(item.term)
                .font(.system(size: 56, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.4)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            if let pronunciation = item.pronunciation, ProgressStore.shared.showsPronunciation {
                Text(pronunciation)
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }

            Text(item.definition)
                .font(.title2)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            if let example = item.example {
                VStack(spacing: 6) {
                    Text(example.text)
                        .font(.title3)
                    if let translation = example.translation {
                        Text(translation)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding()
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 16))
                .padding(.horizontal)
            }

            Spacer()

            Button {
                ProgressStore.shared.markKnown(item.id)
                refresh()
            } label: {
                Label("I know this", systemImage: "checkmark.circle")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.horizontal)
            .padding(.bottom)
        }
    }

    private func refresh() {
        streak = ProgressStore.shared.streakCount
        daily = DailyItemEngine.todayItem(
            level: ProgressStore.shared.level,
            knownIDs: ProgressStore.shared.knownItemIDs,
            activePackIDs: ProgressStore.shared.effectiveActivePackIDs
        )
    }
}