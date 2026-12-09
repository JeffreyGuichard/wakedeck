import Foundation

/// Identifiers shared between the app and the widget extension.
enum WidgetKind {
    static let card = "Card"
}

/// Builds the widget timeline as a BATCH of pre-dated entries so WidgetKit
/// can render future slots locally without contacting the provider at every
/// cadence boundary (one request per batch instead of one per slot).
///
/// Per the plan (DEVELOPERS.md, "Timed rotation" milestone 2): 12 future
/// entries per timeline — about an hour at 5 minutes, half a day at hourly,
/// twelve midnights at daily. The next batch is requested when the
/// PENULTIMATE entry is due, so one scheduled card remains as a buffer if
/// iOS defers the reload.
///
/// Pure date math — unit-testable without WidgetKit.
enum TimelineScheduler {
    /// Future entries per timeline (the provider prepends a "now" entry).
    static let futureEntryCount = 12

    /// Start of the day AFTER `date` (local midnight rollover point).
    static func endOfDay(from date: Date) -> Date {
        let calendar = Calendar.current
        return calendar.startOfDay(
            for: calendar.date(byAdding: .day, value: 1, to: date)!
        )
    }

    /// The next `count` slot boundary dates after `now`. Boundaries may cross
    /// midnight — that is intentional (daily cadence schedules future
    /// midnights; hourly schedules cross the day boundary).
    static func upcomingBoundaries(from now: Date,
                                   cadence: Cadence,
                                   count: Int = futureEntryCount) -> [Date] {
        var boundaries: [Date] = []
        var boundary = CardEngine.nextBoundary(after: now, cadence: cadence)
        while boundaries.count < count {
            boundaries.append(boundary)
            boundary = CardEngine.nextBoundary(after: boundary, cadence: cadence)
        }
        return boundaries
    }

    /// When to request the next timeline: at the PENULTIMATE entry's date,
    /// leaving the final entry as a buffer against deferred reloads.
    /// Returns nil when there aren't at least two entries.
    static func reloadRequestDate(entryDates: [Date]) -> Date? {
        guard entryDates.count >= 2 else { return nil }
        return entryDates[entryDates.count - 2]
    }
}