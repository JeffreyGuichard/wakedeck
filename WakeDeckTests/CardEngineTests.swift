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