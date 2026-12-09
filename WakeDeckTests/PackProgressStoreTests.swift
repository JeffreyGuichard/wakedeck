import XCTest
@testable import WakeDeck

/// Tests for ProgressStore's per-pack study persistence. Uses unique pack ids
/// per test so cases don't interfere through the shared App Group defaults.
final class PackProgressStoreTests: XCTestCase {

    private let store = ProgressStore.shared

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func testBeginPassAuthoredBookmarksFirstCard() {
        let ids = ["pp1-a", "pp1-b", "pp1-c"]
        let order = store.beginPass(packID: "pp1", mode: .authored, itemIDs: ids)
        XCTAssertEqual(order, ids)

        let progress = store.packProgress("pp1", currentIDs: Set(ids))
        XCTAssertEqual(progress.bookmarkID, "pp1-a")
        XCTAssertEqual(progress.orderMode, .authored)
        XCTAssertEqual(progress.passOrder, ids)
    }

    func testBeginPassShuffledBookmarksFirstOfPermutation() {
        let ids = (1...6).map { "pp2-\($0)" }
        let order = store.beginPass(packID: "pp2", mode: .shuffled, itemIDs: ids)
        XCTAssertEqual(Set(order), Set(ids))

        let progress = store.packProgress("pp2", currentIDs: Set(ids))
        XCTAssertEqual(progress.bookmarkID, order.first)
        XCTAssertEqual(progress.orderMode, .shuffled)
    }

    func testMarkStudiedDeduplicates() {
        store.markStudied(packID: "pp3", itemID: "pp3-a")
        store.markStudied(packID: "pp3", itemID: "pp3-b")
        store.markStudied(packID: "pp3", itemID: "pp3-a") // replay

        let progress = store.packProgress("pp3", currentIDs: ["pp3-a", "pp3-b"])
        XCTAssertEqual(progress.studiedIDs, ["pp3-a", "pp3-b"])
    }

    func testSetBookmarkClearsWhenNil() {
        store.beginPass(packID: "pp4", mode: .authored, itemIDs: ["pp4-a", "pp4-b"])
        store.setBookmark(packID: "pp4", itemID: "pp4-b")
        XCTAssertEqual(store.packProgress("pp4", currentIDs: ["pp4-a", "pp4-b"]).bookmarkID,
                       "pp4-b")
        store.setBookmark(packID: "pp4", itemID: nil)
        XCTAssertNil(store.packProgress("pp4", currentIDs: ["pp4-a", "pp4-b"]).bookmarkID)
    }

    func testReadFiltersStaleIDsFromContentUpdate() {
        store.beginPass(packID: "pp5", mode: .authored, itemIDs: ["pp5-a", "pp5-b", "pp5-c"])
        store.markStudied(packID: "pp5", itemID: "pp5-b")
        store.setBookmark(packID: "pp5", itemID: "pp5-c")

        // "pp5-c" removed by a content update.
        let progress = store.packProgress("pp5", currentIDs: ["pp5-a", "pp5-b"])
        XCTAssertEqual(progress.studiedIDs, ["pp5-b"])
        XCTAssertNil(progress.bookmarkID)
        XCTAssertEqual(progress.passOrder, ["pp5-a", "pp5-b"])
    }

    func testOrderModeIsRememberedAcrossPasses() {
        store.beginPass(packID: "pp6", mode: .shuffled, itemIDs: ["pp6-a", "pp6-b"])
        store.setBookmark(packID: "pp6", itemID: nil) // pass finished

        let progress = store.packProgress("pp6", currentIDs: ["pp6-a", "pp6-b"])
        XCTAssertEqual(progress.orderMode, .shuffled)

        // A new authored pass overrides the remembered mode.
        store.beginPass(packID: "pp6", mode: .authored, itemIDs: ["pp6-a", "pp6-b"])
        XCTAssertEqual(store.packProgress("pp6", currentIDs: ["pp6-a", "pp6-b"]).orderMode,
                       .authored)
    }

    func testProgressIsIndependentPerPack() {
        store.beginPass(packID: "pp7a", mode: .authored, itemIDs: ["x"])
        store.markStudied(packID: "pp7a", itemID: "x")

        let other = store.packProgress("pp7b", currentIDs: ["x"])
        XCTAssertEqual(other.studiedIDs, [])
        XCTAssertNil(other.bookmarkID)
    }
}