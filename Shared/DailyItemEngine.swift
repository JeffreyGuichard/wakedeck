import Foundation

/// Deterministic "item of the day" selection across the user's active packs.
///
/// Both the app and the widget call this with the same inputs, so they always
/// agree without a backend. When multiple packs are active, the pack itself
/// rotates day by day — enabling several packs "combines" them into one
/// daily rotation. Known items are skipped; if everything in a pack is known,
/// it falls back to review mode.
enum DailyItemEngine {
    struct DailyItem {
        let pack: StudyPack
        let item: StudyItem
    }

    static func todayItem(
        date: Date = Date(),
        level: Level,
        knownIDs: Set<String> = [],
        activePackIDs: [String] = []
    ) -> DailyItem? {
        let day = dayIndex(for: date)

        // Choose today's pack (rotation across active packs).
        let allPacks = PackStore.shared.packs
        let active = activePackIDs.isEmpty
            ? allPacks
            : allPacks.filter { activePackIDs.contains($0.id) }
        guard !active.isEmpty else { return nil }
        let pack = active[day % active.count]

        // Choose today's item within that pack, skipping known ones.
        let all = PackStore.shared.items(packID: pack.id).filter { $0.level.rawValue <= level.rawValue }
        guard !all.isEmpty else { return nil }
        let unknown = all.filter { !knownIDs.contains($0.id) }
        let pool = unknown.isEmpty ? all : unknown

        return DailyItem(pack: pack, item: pool[pickIndex(pool: pool, seed: day)])
    }

    /// Day number since the start of the year — changes once per day,
    /// stable across app/widget.
    static func dayIndex(for date: Date) -> Int {
        let calendar = Calendar(identifier: .gregorian)
        let startOfYear = calendar.date(from: calendar.dateComponents([.year], from: date))!
        return calendar.dateComponents([.day], from: startOfYear, to: date).day ?? 0
    }

    /// FNV-1a hash of (item ids, day) -> index into the pool.
    private static func pickIndex(pool: [StudyItem], seed: Int) -> Int {
        var hash: UInt64 = 1469598103934665603
        func mix(_ string: String) {
            for byte in string.utf8 {
                hash ^= UInt64(byte)
                hash = hash &* 1099511628211
            }
        }
        for item in pool { mix(item.id) }
        mix(String(seed))
        return Int(hash % UInt64(pool.count))
    }
}