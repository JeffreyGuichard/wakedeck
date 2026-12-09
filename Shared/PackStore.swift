import Foundation

/// Loads all study packs bundled with the app (or widget extension) and keeps
/// them indexed by pack id. Content ships as JSON in the bundle — fully offline.
enum PackStore {
    static let shared = PackStore()

    private(set) var packs: [StudyPack] = []
    private(set) var itemsByPack: [String: [StudyItem]] = [:]

    private init() {
        load()
    }

    private func load() {
        guard
            let manifestURL = Bundle.main.url(forResource: "manifest", withExtension: "json"),
            let manifestData = try? Data(contentsOf: manifestURL),
            let fileNames = try? JSONDecoder().decode([String].self, from: manifestData)
        else { return }

        for fileName in fileNames {
            let url = Bundle.main.url(forResource: fileName, withExtension: "json", subdirectory: "packs")
                ?? Bundle.main.url(forResource: fileName, withExtension: "json")
            guard
                let url,
                let data = try? Data(contentsOf: url),
                let packFile = try? JSONDecoder().decode(PackFile.self, from: data)
            else { continue }
            packs.append(packFile.pack)
            itemsByPack[packFile.pack.id] = packFile.items
        }
    }

    func pack(id: String) -> StudyPack? {
        packs.first { $0.id == id }
    }

    /// All items across the given packs (empty list = all packs).
    func items(packIDs: [String] = []) -> [(pack: StudyPack, item: StudyItem)] {
        let selected = packIDs.isEmpty ? packs : packs.filter { packIDs.contains($0.id) }
        return selected.flatMap { pack in
            (itemsByPack[pack.id] ?? []).map { (pack, $0) }
        }
    }

    func items(packID: String) -> [StudyItem] {
        itemsByPack[packID] ?? []
    }
}