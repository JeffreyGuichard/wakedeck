import SwiftUI

struct BrowseView: View {
    @State private var search = ""
    @State private var knownIDs: Set<String> = []

    private var filtered: [(pack: StudyPack, item: StudyItem)] {
        let all = PackStore.shared.items()
        guard !search.isEmpty else { return all }
        return all.filter {
            $0.item.term.localizedCaseInsensitiveContains(search)
                || $0.item.definition.localizedCaseInsensitiveContains(search)
        }
    }

    private var grouped: [(pack: StudyPack, entries: [(StudyItem)])] {
        let dict = Dictionary(grouping: filtered, by: { $0.pack.id })
        return PackStore.shared.packs.compactMap { pack in
            guard let entries = dict[pack.id], !entries.isEmpty else { return nil }
            return (pack, entries.map(\.item))
        }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(grouped, id: \.pack.id) { group in
                    Section {
                        ForEach(group.entries) { item in
                            row(item)
                        }
                    } header: {
                        Label(group.pack.title, systemImage: group.pack.subject.symbolName)
                    }
                }
            }
            .searchable(text: $search, prompt: "Search terms or definitions")
            .navigationTitle("Browse")
        }
        .onAppear { knownIDs = ProgressStore.shared.knownItemIDs }
    }

    @ViewBuilder
    private func row(_ item: StudyItem) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(item.term)
                    .font(.title3.weight(.semibold))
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
                Button("Mark Learning") { toggle(item) }
                    .tint(.orange)
            } else {
                Button("Know It") { toggle(item) }
                    .tint(.green)
            }
        }
    }

    private func toggle(_ item: StudyItem) {
        var ids = ProgressStore.shared.knownItemIDs
        if ids.contains(item.id) {
            ids.remove(item.id)
        } else {
            ids.insert(item.id)
        }
        ProgressStore.shared.knownItemIDs = ids
        knownIDs = ids
    }
}