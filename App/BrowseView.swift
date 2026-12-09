import SwiftUI

struct BrowseView: View {
    @State private var search = ""
    @State private var knownIDs: Set<String> = []

    private var filtered: [VocabularyWord] {
        let all = VocabularyStore.shared.words
        guard !search.isEmpty else { return all }
        return all.filter {
            $0.hangul.contains(search)
                || $0.meaning.localizedCaseInsensitiveContains(search)
                || $0.romanization.localizedCaseInsensitiveContains(search)
        }
    }

    var body: some View {
        NavigationStack {
            List(filtered) { word in
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(word.hangul)
                            .font(.title2.weight(.semibold))
                        Text("\(word.romanization) — \(word.meaning)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if knownIDs.contains(word.id) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    }
                }
                .swipeActions {
                    if knownIDs.contains(word.id) {
                        Button("Mark Learning") { toggle(word) }
                            .tint(.orange)
                    } else {
                        Button("Know It") { toggle(word) }
                            .tint(.green)
                    }
                }
            }
            .searchable(text: $search, prompt: "Search Korean or English")
            .navigationTitle("Words")
        }
        .onAppear { knownIDs = ProgressStore.shared.knownWordIDs }
    }

    private func toggle(_ word: VocabularyWord) {
        var ids = ProgressStore.shared.knownWordIDs
        if ids.contains(word.id) {
            ids.remove(word.id)
        } else {
            ids.insert(word.id)
        }
        ProgressStore.shared.knownWordIDs = ids
        knownIDs = ids
    }
}