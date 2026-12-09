import SwiftUI
import WidgetKit

/// Pack detail: progress, study-order choice, Start/Continue, and the card
/// list. Studying here is self-paced and independent of the widget rotation.
struct PackDetailView: View {
    let packID: String

    @State private var items: [StudyItem] = []
    @State private var progress = PackProgress()
    @State private var knownIDs: Set<String> = []
    @State private var search = ""
    @State private var studying = false

    private var pack: StudyPack? { PackStore.shared.pack(id: packID) }
    private var currentIDs: Set<String> { Set(items.map(\.id)) }
    private var studiedCount: Int { progress.studiedIDs.count }
    private var canResume: Bool { progress.bookmarkID != nil }

    private var filteredItems: [StudyItem] {
        guard !search.isEmpty else { return items }
        return items.filter {
            $0.term.localizedCaseInsensitiveContains(search)
                || $0.definition.localizedCaseInsensitiveContains(search)
        }
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    ProgressView(value: Double(studiedCount),
                                 total: Double(max(items.count, 1)))
                    Text("\(studiedCount) of \(items.count) studied")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Picker("Study order", selection: $progress.orderMode) {
                        ForEach(StudyOrderMode.allCases) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: progress.orderMode) { _, _ in
                        // Remember the choice for the next pass.
                        saveProgress()
                    }

                    Button(canResume ? "Continue" : "Start") {
                        if !canResume {
                            ProgressStore.shared.beginPass(
                                packID: packID,
                                mode: progress.orderMode,
                                itemIDs: items.map(\.id)
                            )
                        }
                        studying = true
                    }
                    .buttonStyle(.borderedProminent)
                    .frame(maxWidth: .infinity)
                    .disabled(items.isEmpty)
                }
                .padding(.vertical, 4)
            }

            Section("Cards") {
                ForEach(filteredItems) { item in
                    cardRow(item)
                }
            }
        }
        .navigationTitle(pack?.title ?? "Pack")
        .searchable(text: $search, prompt: "Search cards")
        .onAppear { reload() }
        .navigationDestination(isPresented: $studying) {
            StudyView(packID: packID)
        }
    }

    @ViewBuilder
    private func cardRow(_ item: StudyItem) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(item.term)
                        .font(.body.weight(.semibold))
                    if progress.studiedIDs.contains(item.id) {
                        Image(systemName: "eye")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                HStack(spacing: 6) {
                    if let pronunciation = item.pronunciation {
                        Text(pronunciation)
                            .foregroundStyle(.secondary)
                        Text("—")
                            .foregroundStyle(.secondary)
                    }
                    Text(item.definition)
                        .foregroundStyle(.secondary)
                }
                .font(.subheadline)
            }
            Spacer()
            if knownIDs.contains(item.id) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }
        }
        .swipeActions {
            if knownIDs.contains(item.id) {
                Button("Mark Learning") { toggleKnown(item) }
                    .tint(.orange)
            } else {
                Button("Know It") { toggleKnown(item) }
                    .tint(.green)
            }
        }
    }

    private func reload() {
        items = PackStore.shared.items(packID: packID)
        knownIDs = ProgressStore.shared.knownItemIDs
        progress = ProgressStore.shared.packProgress(packID, currentIDs: currentIDs)
    }

    private func saveProgress() {
        ProgressStore.shared.savePackProgress(progress, for: packID)
    }

    private func toggleKnown(_ item: StudyItem) {
        var ids = ProgressStore.shared.knownItemIDs
        if ids.contains(item.id) {
            ids.remove(item.id)
        } else {
            ids.insert(item.id)
        }
        ProgressStore.shared.knownItemIDs = ids
        knownIDs = ids
        // Known state feeds the widget's card pool.
        WidgetRefresh.reloadCard()
    }
}