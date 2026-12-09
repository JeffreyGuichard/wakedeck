import SwiftUI
import WidgetKit

/// Self-paced study session for one pack: Reveal the answer, Next records the
/// card as studied and advances, Finish on the last card. The bookmark and
/// studied count persist, so the learner can stop and resume any time.
struct StudyView: View {
    let packID: String
    @Environment(\.dismiss) private var dismiss

    @State private var items: [StudyItem] = []
    @State private var order: [String] = []
    @State private var index = 0
    @State private var revealed = false
    @State private var finished = false

    private var currentItem: StudyItem? {
        guard order.indices.contains(index) else { return nil }
        return items.first { $0.id == order[index] }
    }

    private var isLastCard: Bool { index == order.count - 1 }

    var body: some View {
        Group {
            if finished {
                finishedView
            } else if let item = currentItem {
                cardView(item)
            } else {
                ProgressView()
            }
        }
        .navigationTitle(pack?.title ?? "Study")
        .onAppear { load() }
    }

    private var pack: StudyPack? { PackStore.shared.pack(id: packID) }

    // MARK: Card

    @ViewBuilder
    private func cardView(_ item: StudyItem) -> some View {
        VStack(spacing: 20) {
            Text("\(index + 1) of \(order.count)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .padding(.top)

            Text(item.term)
                .font(.system(size: 52, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.4)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            if revealed {
                if let pronunciation = item.pronunciation,
                   ProgressStore.shared.showsPronunciation {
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
            } else {
                Text("Tap Reveal when you've recalled the meaning")
                    .font(.footnote)
                    .foregroundStyle(.tertiary)
            }

            Spacer()

            Button(revealed ? (isLastCard ? "Finish" : "Next") : "Reveal") {
                if revealed {
                    advance(from: item)
                } else {
                    revealed = true
                }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .frame(maxWidth: .infinity)
            .padding(.horizontal)
            .padding(.bottom)
        }
    }

    // MARK: Finished

    @ViewBuilder
    private var finishedView: some View {
        let studied = ProgressStore.shared
            .packProgress(packID, currentIDs: Set(items.map(\.id)))
            .studiedIDs.count
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 64))
                .foregroundStyle(.green)
            Text("Pass complete")
                .font(.title2.weight(.semibold))
            Text("\(studied) of \(items.count) cards studied in this pack")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Button("Study again") {
                restartPass()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .frame(maxWidth: .infinity)
            Button("Done") {
                dismiss()
            }
            .controlSize(.large)
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal)
        .padding(.bottom)
    }

    // MARK: Actions

    private func load() {
        items = PackStore.shared.items(packID: packID)
        let ids = Set(items.map(\.id))
        let progress = ProgressStore.shared.packProgress(packID, currentIDs: ids)

        if let resumed = StudyLogic.resume(
            storedOrder: progress.passOrder,
            bookmarkID: progress.bookmarkID,
            currentIDs: ids
        ) {
            order = resumed.order
            index = resumed.index
            return
        }

        // No resumable pass (e.g. deep link or finished pass) — start fresh.
        order = ProgressStore.shared.beginPass(
            packID: packID,
            mode: progress.orderMode,
            itemIDs: items.map(\.id)
        )
        index = 0
    }

    private func advance(from item: StudyItem) {
        ProgressStore.shared.markStudied(packID: packID, itemID: item.id)
        WidgetRefresh.reloadCard()
        if !isLastCard {
            index += 1
            ProgressStore.shared.setBookmark(packID: packID, itemID: order[index])
            revealed = false
        } else {
            // Pass complete: clear the bookmark so the pack shows "Start".
            ProgressStore.shared.setBookmark(packID: packID, itemID: nil)
            finished = true
        }
    }

    private func restartPass() {
        let progress = ProgressStore.shared.packProgress(
            packID,
            currentIDs: Set(items.map(\.id))
        )
        order = ProgressStore.shared.beginPass(
            packID: packID,
            mode: progress.orderMode,
            itemIDs: items.map(\.id)
        )
        index = 0
        revealed = false
        finished = false
    }
}