import Foundation

/// Deterministic "word of the day" selection.
///
/// Both the app and the widget call this with the same inputs, so they always
/// agree on today's word without any backend. Words the learner has marked as
/// known are skipped; if they've learned everything at their level, the pool
/// falls back to all words (review mode).
enum DailyWordEngine {
    static func todayWord(
        date: Date = Date(),
        level: Level,
        knownIDs: Set<String> = []
    ) -> VocabularyWord? {
        let all = VocabularyStore.shared.words(for: level)
        let unknown = all.filter { !knownIDs.contains($0.id) }
        let pool = unknown.isEmpty ? all : unknown
        guard !pool.isEmpty else { return nil }

        let day = dayIndex(for: date)
        return pool[pickIndex(pool: pool, day: day, offset: 0)]
    }

    /// Day number since an epoch, stable across app/widget and time zones
    /// (we only care that it changes once per day).
    static func dayIndex(for date: Date) -> Int {
        let calendar = Calendar(identifier: .gregorian)
        let startOfYear = calendar.date(from: calendar.dateComponents([.year], from: date))!
        return calendar.dateComponents([.day], from: startOfYear, to: date).day ?? 0
    }

    /// FNV-1a style mix of (word id, day, offset) -> index into the pool.
    private static func pickIndex(pool: [VocabularyWord], day: Int, offset: Int) -> Int {
        var hash: UInt64 = 1469598103934665603
        func mix(_ string: String) {
            for byte in string.utf8 {
                hash ^= UInt64(byte)
                hash = hash &* 1099511628211
            }
        }
        for word in pool { mix(word.id) }
        mix(String(day))
        mix(String(offset))
        return Int(hash % UInt64(pool.count))
    }
}