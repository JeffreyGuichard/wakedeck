import SwiftUI

/// Root browse: one row per study pack with study progress. Tapping a pack
/// opens its detail view (cards + self-paced study flow).
struct BrowseView: View {
    @State private var search = ""

    private var packs: [StudyPack] {
        guard !search.isEmpty else { return PackStore.shared.packs }
        return PackStore.shared.packs.filter {
            $0.title.localizedCaseInsensitiveContains(search)
        }
    }

    var body: some View {
        NavigationStack {
            List(packs) { pack in
                NavigationLink(value: pack.id) {
                    PackRow(pack: pack)
                }
            }
            .navigationTitle("Browse")
            .searchable(text: $search, prompt: "Search packs")
            .navigationDestination(for: String.self) { packID in
                PackDetailView(packID: packID)
            }
        }
    }
}

struct PackRow: View {
    let pack: StudyPack

    private var itemCount: Int {
        PackStore.shared.items(packID: pack.id).count
    }

    private var studiedCount: Int {
        ProgressStore.shared.packProgress(pack.id, currentIDs: Set(Self.itemIDs(pack)))
            .studiedIDs.count
    }

    private static func itemIDs(_ pack: StudyPack) -> [String] {
        PackStore.shared.items(packID: pack.id).map(\.id)
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: pack.subject.symbolName)
                .font(.title3)
                .frame(width: 28)
                .foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(pack.title)
                    .font(.body.weight(.medium))
                Text(pack.subject.label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text("\(studiedCount)/\(itemCount)")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}