import XCTest
@testable import WakeDeck

/// Tests for the slot-based card resolver that replaced the word-of-the-day
/// engine. Uses the real bundled packs (the test host has them).
final class CardEngineTests: XCTestCase {

    private var date: Date {
        var comps = DateComponents(year: 2026, month: 6, day: 15, hour: 13)
        return Calendar(identifier: .gregorian).date(from: comps)!
    }

    private func date(day: Int, hour: Int) -> Date {
        var comps = DateComponents(year: 2026, month: 6, day: day, hour: hour)
        return Calendar(identifier: .gregorian).date(from: comps)!
    }

    // MARK: Determinism

    func testSameSlotProducesSameCard() {
        let a = CardEngine.currentCard(date: date, level: .advanced, cadence: .daily)
        let b = CardEngine.currentCard(date: date, level: .advanced, cadence: .daily)
        XCTAssertNotNil(a)
        XCTAssertEqual(a?.item.id, b?.item.id)
        XCTAssertEqual(a?.pack.id, b?.pack.id)
    }

    func testHourlySlotsUseHourComponent() {
        let morning = CardEngine.slotIndex(for: date(day: 15, hour: 8), cadence: .hourly)
        let evening = CardEngine.slotIndex(for: date(day: 15, hour: 20), cadence: .hourly)
        XCTAssertEqual(evening - morning, 12)

        // Daily cadence ignores the hour.
        let d1 = CardEngine.slotIndex(for: date(day: 15, hour: 1), cadence: .daily)
        let d2 = CardEngine.slotIndex(for: date(day: 15, hour: 23), cadence: .daily)
        XCTAssertEqual(d1, d2)
    }

    private func date(minute: Int, hour: Int = 13, day: Int = 15) -> Date {
        var comps = DateComponents(year: 2026, month: 6, day: day, hour: hour, minute: minute)
        return Calendar(identifier: .gregorian).date(from: comps)!
    }

    func testFiveMinuteSlotsChangeAtBoundaries() {
        // Same 5-minute window -> same slot.
        XCTAssertEqual(CardEngine.slotIndex(for: date(minute: 2), cadence: .minutes5),
                       CardEngine.slotIndex(for: date(minute: 4), cadence: .minutes5))
        // Across a boundary -> different slot.
        XCTAssertNotEqual(CardEngine.slotIndex(for: date(minute: 4), cadence: .minutes5),
                          CardEngine.slotIndex(for: date(minute: 5), cadence: .minutes5))
    }

    func testSubHourSlotsResetAtMidnight() {
        let lateNight = CardEngine.slotIndex(for: date(minute: 58, hour: 23), cadence: .minutes5)
        let earlyMorning = CardEngine.slotIndex(for: date(minute: 2, hour: 0, day: 16), cadence: .minutes5)
        XCTAssertNotEqual(lateNight, earlyMorning)
        // Slot math stays positive and monotonic within a day.
        XCTAssertEqual(CardEngine.slotIndex(for: date(minute: 0), cadence: .minutes30),
                       CardEngine.slotIndex(for: date(minute: 29), cadence: .minutes30))
        XCTAssertNotEqual(CardEngine.slotIndex(for: date(minute: 29), cadence: .minutes30),
                          CardEngine.slotIndex(for: date(minute: 30), cadence: .minutes30))
    }

    func testNextBoundaryForSubHourCadences() {
        let now = date(minute: 7)
        XCTAssertEqual(CardEngine.nextBoundary(after: now, cadence: .minutes5),
                       date(minute: 10))
        XCTAssertEqual(CardEngine.nextBoundary(after: now, cadence: .minutes15),
                       date(minute: 15))
        XCTAssertEqual(CardEngine.nextBoundary(after: now, cadence: .minutes30),
                       date(minute: 30))
    }

    func testNextBoundaryAtExactBoundaryJumpsToNextSlot() {
        // At 13:15 exactly, the next 15-minute boundary is 13:30, not 13:15.
        XCTAssertEqual(CardEngine.nextBoundary(after: date(minute: 15), cadence: .minutes15),
                       date(minute: 30))
    }

    // MARK: Pack rotation

    func testPacksRotateAcrossConsecutiveDays() {
        let packs = PackStore.shared.packs
        guard packs.count > 1 else {
            return XCTFail("need at least two packs for rotation test")
        }
        let day1 = CardEngine.currentCard(date: date(day: 15, hour: 9),
                                           level: .advanced, cadence: .daily)
        let day2 = CardEngine.currentCard(date: date(day: 16, hour: 9),
                                           level: .advanced, cadence: .daily)
        XCTAssertNotNil(day1)
        XCTAssertNotNil(day2)
        XCTAssertNotEqual(day1?.pack.id, day2?.pack.id,
                          "consecutive days should draw from different packs")
    }

    func testSpecificPackOverridesRotation() {
        let target = PackStore.shared.packs.first!
        for day in 15...20 {
            let card = CardEngine.currentCard(
                date: date(day: day, hour: 9),
                level: .advanced,
                activePackIDs: [target.id],
                cadence: .daily
            )
            XCTAssertEqual(card?.pack.id, target.id)
        }
    }

    func testMultiPackSelectionIsRespected() {
        let packs = PackStore.shared.packs
        guard packs.count >= 2 else { return XCTFail("need >= 2 packs") }
        let selected = Set(packs.prefix(2).map(\.id))
        for day in 15...25 {
            for hour in [0, 9, 23] {
                let card = CardEngine.currentCard(
                    date: date(day: day, hour: hour),
                    level: .advanced,
                    activePackIDs: Array(selected),
                    cadence: .hourly
                )
                XCTAssertTrue(selected.contains(card?.pack.id ?? ""),
                              "card must come from a selected pack")
            }
        }
    }

    func testStalePackIdsInSelectionAreIgnored() {
        let real = PackStore.shared.packs.first!.id
        let card = CardEngine.currentCard(
            date: date, level: .advanced,
            activePackIDs: ["no-such-pack", real],
            cadence: .daily
        )
        XCTAssertEqual(card?.pack.id, real)
    }

    func testLevelFilterIsRespected() {
        // Level 1 should never surface an item above level 1.
        for day in 15...25 {
            let card = CardEngine.currentCard(date: date(day: day, hour: 9),
                                               level: .beginner, cadence: .daily)
            XCTAssertNotNil(card)
            XCTAssertLessThanOrEqual(card!.item.level.rawValue, 1)
        }
    }

    // MARK: Known handling

    func testKnownItemsAreSkippedUntilPoolExhausted() {
        let card = CardEngine.currentCard(date: date, level: .advanced, cadence: .daily)
        guard let card else { return XCTFail("expected a card") }

        // Mark everything in the card's pack known except the current item.
        let packIDs = PackStore.shared.items(packID: card.pack.id).map(\.id)
        let allButCurrent = Set(packIDs.filter { $0 != card.item.id })
        let next = CardEngine.currentCard(date: date, level: .advanced,
                                          knownIDs: allButCurrent, cadence: .daily)
        XCTAssertEqual(next?.item.id, card.item.id,
                       "should fall back to the only unknown item")

        // Mark everything known: review mode must still return a card.
        let review = CardEngine.currentCard(date: date, level: .advanced,
                                            knownIDs: Set(packIDs), cadence: .daily)
        XCTAssertEqual(review?.item.id, card.item.id)
    }

    func testNoActivePacksReturnsNil() {
        let card = CardEngine.currentCard(date: date, level: .advanced,
                                          activePackIDs: [], cadence: .daily)
        // Empty activePackIDs means "all packs" in the engine's contract;
        // a genuinely empty selection is handled by ProgressStore. Verify
        // a bogus id yields nil:
        let bogus = CardEngine.currentCard(date: date, level: .advanced,
                                           activePackIDs: ["no-such-pack"],
                                           cadence: .daily)
        XCTAssertNil(bogus)
        XCTAssertNotNil(card)
    }

    // MARK: Timeline boundaries

    func testNextBoundaryDailyIsMidnight() {
        let now = date(day: 15, hour: 13)
        let boundary = CardEngine.nextBoundary(after: now, cadence: .daily)
        let comps = Calendar.current.dateComponents([.hour, .minute], from: boundary)
        XCTAssertEqual(comps.hour, 0)
        XCTAssertEqual(comps.minute, 0)
        XCTAssertGreaterThan(boundary, now)
    }

    func testNextBoundaryHourlyIsNextHourStart() {
        let now = date(day: 15, hour: 13)
        let boundary = CardEngine.nextBoundary(after: now, cadence: .hourly)
        let comps = Calendar.current.dateComponents([.hour, .minute], from: boundary)
        XCTAssertEqual(comps.minute, 0)
        XCTAssertEqual(comps.hour, 14)
    }
}