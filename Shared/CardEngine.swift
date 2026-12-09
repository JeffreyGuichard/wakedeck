import Foundation

/// How often the widget's card changes.
///
/// Sub-hourly cadences are requests, not guarantees: iOS throttles widget
/// timeline reloads to protect battery, so a 5-minute cadence may update
/// less often in practice.
enum Cadence: String, Codable, CaseIterable, Identifiable {
    case minutes5
    case minutes10
    case minutes15
    case minutes30
    case hourly
    case daily

    var id: String { rawValue }

    var label: String {
        switch self {
        case .minutes5: return "Every 5 minutes"
        case .minutes10: return "Every 10 minutes"
        case .minutes15: return "Every 15 minutes"
        case .minutes30: return "Every 30 minutes"
        case .hourly: return "Hourly"
        case .daily: return "Daily"
        }
    }

    var detail: String {
        switch self {
        case .minutes5: return "For frequent phone pickups (iOS may defer)"
        case .minutes10: return "For frequent phone pickups (iOS may defer)"
        case .minutes15: return "For frequent phone pickups (iOS may defer)"
        case .minutes30: return "For frequent phone pickups (iOS may defer)"
        case .hourly: return "A new card every hour"
        case .daily: return "A new card every morning"
        }
    }

    /// Minutes per slot, or nil for daily/hourly.
    var minutesPerSlot: Int? {
        switch self {
        case .minutes5: return 5
        case .minutes10: return 10
        case .minutes15: return 15
        case .minutes30: return 30
        case .hourly, .daily: return nil
        }
    }

    /// Slots per day (used for slot arithmetic).
    var slotsPerDay: Int {
        switch self {
        case .daily: return 1
        case .hourly: return 24
        case .minutes5: return 288
        case .minutes10: return 144
        case .minutes15: return 96
        case .minutes30: return 48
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

    /// - Parameter manualAdvance: extra positions to walk forward from the
    ///   scheduled pick (Next taps). Walks the eligible pool in bundled
    ///   order and wraps after a full pass.
    static func currentCard(
        date: Date = Date(),
        level: Level,
        knownIDs: Set<String> = [],
        activePackIDs: [String] = [],
        cadence: Cadence,
        manualAdvance: Int = 0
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

        let base = pool[pickIndex(pool: pool, slot: slot)]
        guard manualAdvance != 0,
              let baseIndex = pool.firstIndex(where: { $0.id == base.id })
        else {
            return Card(pack: pack, item: base)
        }
        let count = pool.count
        let offset = ((manualAdvance % count) + count) % count
        return Card(pack: pack, item: pool[(baseIndex + offset) % count])
    }

    /// Monotonic slot index: changes at the cadence boundary and resets
    /// the intra-day component at midnight.
    static func slotIndex(for date: Date, cadence: Cadence) -> Int {
        let calendar = Calendar(identifier: .gregorian)
        let day = dayIndex(for: date)
        switch cadence {
        case .daily:
            return day
        case .hourly:
            return day * 24 + calendar.component(.hour, from: date)
        case .minutes5:
            return day * 288 + calendar.component(.minute, from: date) / 5
        case .minutes10:
            return day * 144 + calendar.component(.minute, from: date) / 10
        case .minutes15:
            return day * 96 + calendar.component(.minute, from: date) / 15
        case .minutes30:
            return day * 48 + calendar.component(.minute, from: date) / 30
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
        case .minutes5, .minutes10, .minutes15, .minutes30:
            let n = cadence.minutesPerSlot!
            let comps = calendar.dateComponents([.hour, .minute], from: date)
            let minuteOfDay = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            let addMinutes = n - (minuteOfDay % n)
            return calendar.date(byAdding: .minute, value: addMinutes, to: date)!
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