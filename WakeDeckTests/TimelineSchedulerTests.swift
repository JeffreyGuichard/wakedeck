import XCTest
@testable import WakeDeck

/// Tests for batched timeline generation — the mechanism that keeps fast
/// cadences cheap: one provider call per batch instead of one per slot.
final class TimelineSchedulerTests: XCTestCase {

    private func date(hour: Int, minute: Int = 0, day: Int = 15) -> Date {
        var comps = DateComponents(year: 2026, month: 6, day: day, hour: hour, minute: minute)
        return Calendar(identifier: .gregorian).date(from: comps)!
    }

    // MARK: endOfDay

    func testEndOfDayIsNextMidnight() {
        let end = TimelineScheduler.endOfDay(from: date(hour: 13, minute: 30))
        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: end)
        XCTAssertEqual(comps.day, 16)
        XCTAssertEqual(comps.hour, 0)
        XCTAssertEqual(comps.minute, 0)
    }

    // MARK: upcomingBoundaries

    func testDailySchedulesTwelveFutureMidnights() {
        let boundaries = TimelineScheduler.upcomingBoundaries(
            from: date(hour: 13), cadence: .daily
        )
        XCTAssertEqual(boundaries.count, TimelineScheduler.futureEntryCount)
        let calendar = Calendar.current
        let first = calendar.dateComponents([.day, .hour], from: boundaries[0])
        XCTAssertEqual(first.day, 16) // next midnight
        XCTAssertEqual(first.hour, 0)
        // Each subsequent boundary is one day later.
        for i in 1..<boundaries.count {
            XCTAssertEqual(boundaries[i], calendar.date(byAdding: .day, value: 1, to: boundaries[i - 1]))
        }
    }

    func testHourlySchedulesTwelveHoursCrossingMidnight() {
        let boundaries = TimelineScheduler.upcomingBoundaries(
            from: date(hour: 13, minute: 30), cadence: .hourly
        )
        XCTAssertEqual(boundaries.count, TimelineScheduler.futureEntryCount)
        let first = Calendar.current.dateComponents([.day, .hour, .minute], from: boundaries[0])
        XCTAssertEqual(first.day, 15)
        XCTAssertEqual(first.hour, 14)
        XCTAssertEqual(first.minute, 0)
        let last = Calendar.current.dateComponents([.day, .hour], from: boundaries.last!)
        XCTAssertEqual(last.day, 16) // 01:00 the next day
        XCTAssertEqual(last.hour, 1)
    }

    func testSubHourlySchedulesCrossMidnight() {
        // 23:50 with a 5-minute cadence: 23:55, then midnight and beyond.
        let boundaries = TimelineScheduler.upcomingBoundaries(
            from: date(hour: 23, minute: 50), cadence: .minutes5
        )
        XCTAssertEqual(boundaries.count, TimelineScheduler.futureEntryCount)
        let first = Calendar.current.dateComponents([.day, .hour, .minute], from: boundaries[0])
        XCTAssertEqual(first.day, 15)
        XCTAssertEqual(first.hour, 23)
        XCTAssertEqual(first.minute, 55)
    }

    func testBoundaryCountIsConfigurable() {
        let boundaries = TimelineScheduler.upcomingBoundaries(
            from: date(hour: 9), cadence: .minutes15, count: 3
        )
        XCTAssertEqual(boundaries.count, 3)
        // 9:15, 9:30, 9:45
        let minutes = boundaries.map { Calendar.current.dateComponents([.minute], from: $0).minute }
        XCTAssertEqual(minutes, [15, 30, 45])
    }

    func testBoundariesAreStrictlyIncreasing() {
        for cadence in Cadence.allCases {
            let boundaries = TimelineScheduler.upcomingBoundaries(
                from: date(hour: 9, minute: 7), cadence: cadence
            )
            for i in 1..<boundaries.count {
                XCTAssertGreaterThan(boundaries[i], boundaries[i - 1],
                                     "\(cadence) boundaries must be ordered")
            }
        }
    }

    // MARK: reloadRequestDate

    func testReloadRequestIsPenultimateEntry() {
        let dates = (0..<13).map { date(hour: $0) } // 13 entries
        let request = TimelineScheduler.reloadRequestDate(entryDates: dates)
        XCTAssertEqual(request, dates[11]) // penultimate, last entry is the buffer
    }

    func testReloadRequestNilWithFewerThanTwoEntries() {
        XCTAssertNil(TimelineScheduler.reloadRequestDate(entryDates: []))
        XCTAssertNil(TimelineScheduler.reloadRequestDate(entryDates: [date(hour: 9)]))
    }

    // MARK: End-to-end with the resolver

    func testBatchedEntriesResolveDistinctCardsAsSlotsAdvance() {
        // Simulate what the provider does: now-entry + boundaries, each
        // resolved via CardEngine. With the full pack set an hourly batch
        // should rotate packs across the day.
        let now = date(hour: 0)
        let cadence: Cadence = .hourly
        let dates = [now] + TimelineScheduler.upcomingBoundaries(from: now, cadence: cadence)
        XCTAssertEqual(dates.count, 1 + TimelineScheduler.futureEntryCount)

        let packs = PackStore.shared.packs
        guard packs.count >= 2 else { return XCTFail("need >= 2 packs") }
        let cards = dates.map {
            CardEngine.currentCard(date: $0, level: .advanced, cadence: cadence)
        }
        for card in cards {
            XCTAssertNotNil(card)
        }
        let distinctPacks = Set(cards.compactMap { $0?.pack.id })
        XCTAssertGreaterThan(distinctPacks.count, 1,
                             "an hourly batch should rotate packs")
    }
}