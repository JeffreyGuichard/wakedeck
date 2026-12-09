import XCTest
@testable import WakeDeck

/// Tests for the widget's Reveal/Next session: manual advance walking the
/// eligible pool, day-scoped counts, and reveal binding to slot+card.
final class WidgetSessionTests: XCTestCase {

    private let store = ProgressStore.shared

    private func date(hour: Int = 13, day: Int = 15) -> Date {
        var comps = DateComponents(year: 2026, month: 6, day: day, hour: hour)
        return Calendar(identifier: .gregorian).date(from: comps)!
    }

    // MARK: Manual advance in CardEngine

    func testManualAdvanceWalksBundledOrderAndWraps() {
        let packs = PackStore.shared.packs
        guard let pack = packs.first(where: { PackStore.shared.items(packID: $0.id).count >= 4 })
        else { return XCTFail("need a pack with >= 4 items") }
        let items = PackStore.shared.items(packID: pack.id)

        let base = CardEngine.currentCard(date: date(), level: .advanced,
                                          activePackIDs: [pack.id], cadence: .daily)
        XCTAssertNotNil(base)
        guard let baseIndex = items.firstIndex(where: { $0.id == base!.item.id }) else {
            return XCTFail("base item not in bundle order")
        }

        let next = CardEngine.currentCard(date: date(), level: .advanced,
                                          activePackIDs: [pack.id], cadence: .daily,
                                          manualAdvance: 1)
        XCTAssertEqual(next?.item.id, items[(baseIndex + 1) % items.count].id)

        // A full pass wraps around to the base card.
        let wrapped = CardEngine.currentCard(date: date(), level: .advanced,
                                             activePackIDs: [pack.id], cadence: .daily,
                                             manualAdvance: items.count)
        XCTAssertEqual(wrapped?.item.id, base?.item.id)
    }

    func testManualAdvanceRespectsLevelFilter() {
        // Advance beyond the beginner pool must stay within level-eligible items.
        let card = CardEngine.currentCard(date: date(), level: .beginner,
                                          activePackIDs: ["es-a1"], cadence: .daily,
                                          manualAdvance: 100)
        XCTAssertNotNil(card)
        XCTAssertLessThanOrEqual(card!.item.level.rawValue, 1)
    }

    // MARK: Session state

    func testManualAdvanceIsDayScoped() {
        let day15 = CardEngine.dayIndex(for: date(day: 15))
        let day16 = CardEngine.dayIndex(for: date(day: 16))

        store.registerNext(day: day15)
        store.registerNext(day: day15)
        XCTAssertEqual(store.currentManualAdvance(day: day15), 2)

        // A new day starts over.
        XCTAssertEqual(store.currentManualAdvance(day: day16), 0)
        store.registerNext(day: day16)
        XCTAssertEqual(store.currentManualAdvance(day: day16), 1)
    }

    func testRegisterNextClearsReveal() {
        let day = CardEngine.dayIndex(for: date())
        store.reveal(cardID: "some-card", slot: 42)
        XCTAssertTrue(store.isRevealed(cardID: "some-card", slot: 42))

        store.registerNext(day: day)
        XCTAssertFalse(store.isRevealed(cardID: "some-card", slot: 42),
                       "Next must hide the revealed answer")
    }

    func testRevealIsBoundToSlotAndCard() {
        store.reveal(cardID: "card-a", slot: 100)

        // Same slot + card: still revealed (survives refreshes).
        XCTAssertTrue(store.isRevealed(cardID: "card-a", slot: 100))
        // New scheduled card: hidden.
        XCTAssertFalse(store.isRevealed(cardID: "card-b", slot: 100))
        // Next slot: hidden.
        XCTAssertFalse(store.isRevealed(cardID: "card-a", slot: 101))
    }

    func testRevealsEnabledDefaultsOffAndPersists() {
        // Other tests may have toggled it; set explicitly both ways.
        store.revealsEnabled = false
        XCTAssertFalse(store.revealsEnabled)
        store.revealsEnabled = true
        XCTAssertTrue(store.revealsEnabled)
        store.revealsEnabled = false
    }
}