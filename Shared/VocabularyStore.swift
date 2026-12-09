import Foundation

/// Loads and indexes vocabulary packs bundled with the app (or widget extension).
/// Content ships as JSON inside the app — everything works fully offline.
enum VocabularyStore {
    static let shared = VocabularyStore()

    private(set) var words: [VocabularyWord] = []

    private init() {
        load()
    }

    private func load() {
        guard
            let url = Bundle.main.url(forResource: "words", withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let decoded = try? JSONDecoder().decode([VocabularyWord].self, from: data)
        else {
            return
        }
        words = decoded
    }

    func words(for level: Level) -> [VocabularyWord] {
        words.filter { $0.level.rawValue <= level.rawValue }
    }

    func word(id: String) -> VocabularyWord? {
        words.first { $0.id == id }
    }
}