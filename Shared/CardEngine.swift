import Foundation

/// How often the widget's card changes.
enum Cadence: String, Codable, CaseIterable, Identifiable {
    case daily
    case hourly

    var id: String { rawValue }

    var label: String {
        switch self {
        case .daily: return "Daily"
        case .hourly: return "Hourly"
        }
    }
}

/// Resolves the widget's current study card from a time slot.
///
/// Replaces the old "word of the day" engine: there is no "Today" concept.
/// A slot is the day number (daily cadence) or day*24 + hour (hourly).
/// The slot selects a pack (rotation across active packs) and an item within
/// it deterministically, so the widget and any app surface agree without a
/// backend. Known items are skipped; falls back to review mode when a pack
/// is fully known.
enum CardEngine {
    struct Card {
        let pack: StudyPack
        let item: StudyItem
    }

    static func currentCard(
        date: Date = Date(),
        level: Level,
        knownIDs: Set<String> = [],
        activePackIDs: [String] = [],
        cadence: Cadence
    ) -> Card? {
        let slot = slotIndex(for: date, cadence: cadence)

        // Today's pack: rotation across the active packs.
        let allPacks = PackStore.shared.packs
        let active = activePackIDs.isEmpty
            ? allPacks
            : allPacks.filter { activePackIDs.contains($0.id) }
        guard !active.isEmpty else { return nil }
        let pack = active[slot % active.count]

        // Today's item within that pack.
        let all = PackStore.shared.items(packID: pack.id)
            .filter { $0.level.rawValue <= level.rawValue }
        guard !all.isEmpty else { return nil }
        let unknown = all.filter { !knownIDs.contains($0.id) }
        let pool = unknown.isEmpty ? all : unknown

        return Card(pack: pack, item: pool[pickIndex(pool: pool, slot: slot)])
    }

    /// Monotonic slot index: changes at midnight (daily) or every hour.
    static func slotIndex(for date: Date, cadence: Cadence) -> Int {
        let calendar = Calendar(identifier: .gregorian)
        let day = dayIndex(for: date)
        switch cadence {
        case .daily:
            return day
        case .hourly:
            return day * 24 + calendar.component(.hour, from: date)
        }
    }

    /// Day number since the start of the year.
    static func dayIndex(for date: Date) -> Int {
        let calendar = Calendar(identifier: .gregorian)
        let startOfYear = calendar.date(from: calendar.dateComponents([.year], from: date))!
        return calendar.dateComponents([.day], from: startOfYear, to: date).day ?? 0
    }

    /// Next time boundary for the timeline reload policy.
    static func nextBoundary(after date: Date, cadence: Cadence) -> Date {
        let calendar = Calendar.current
        switch cadence {
        case .daily:
            return calendar.startOfDay(
                for: calendar.date(byAdding: .day, value: 1, to: date)!
            )
        case .hourly:
            let nextHour = calendar.date(byAdding: .hour, value: 1, to: date)!
            return calendar.dateInterval(of: .hour, for: nextHour)!.start
        }
    }

    /// FNV-1a hash of (item ids, slot) -> index into the pool.
    private static func pickIndex(pool: [StudyItem], slot: Int) -> Int {
        var hash: UInt64 = 1469598103934665603
        func mix(_ string: String) {
            for byte in string.utf8 {
                hash ^= UInt64(byte)
                hash = hash &* 1099511628211
            }
        }
        for item in pool { mix(item.id) }
        mix(String(slot))
        return Int(hash % UInt64(pool.count))
    }
}