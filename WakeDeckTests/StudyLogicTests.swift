import XCTest
@testable import WakeDeck

/// Tests for the pure study-pass logic: shuffle guarantees and resume
/// semantics from the self-paced study plan.
final class StudyLogicTests: XCTestCase {

    // MARK: resolvePassOrder — authored

    func testAuthoredModePreservesBundleOrder() {
        var rng = SplitMix64(seed: 42)
        let ids = ["a", "b", "c", "d", "e"]
        let order = StudyLogic.resolvePassOrder(
            itemIDs: ids, mode: .authored, previous: nil, generator: &rng
        )
        XCTAssertEqual(order, ids)
    }

    // MARK: resolvePassOrder — shuffled

    func testShuffledPassIsAPermutation() {
        var rng = SplitMix64(seed: 7)
        let ids = (1...10).map { "item-\($0)" }
        let order = StudyLogic.resolvePassOrder(
            itemIDs: ids, mode: .shuffled, previous: nil, generator: &rng
        )
        XCTAssertEqual(order.count, ids.count)
        XCTAssertEqual(Set(order), Set(ids), "each card appears exactly once")
    }

    func testConsecutiveShuffledPassesDiffer() {
        var rng = SplitMix64(seed: 123)
        let ids = (1...8).map { "item-\($0)" }
        var previous: [String]?
        for pass in 0..<25 {
            let order = StudyLogic.resolvePassOrder(
                itemIDs: ids, mode: .shuffled, previous: previous, generator: &rng
            )
            if let previous {
                XCTAssertNotEqual(order, previous, "pass \(pass) repeated the previous order")
            }
            XCTAssertEqual(Set(order), Set(ids))
            previous = order
        }
    }

    func testSingleCardPassIsStable() {
        var rng = SplitMix64(seed: 1)
        let order = StudyLogic.resolvePassOrder(
            itemIDs: ["only"], mode: .shuffled, previous: ["only"], generator: &rng
        )
        XCTAssertEqual(order, ["only"])
    }

    func testEmptyPackProducesEmptyOrder() {
        var rng = SplitMix64(seed: 1)
        let order = StudyLogic.resolvePassOrder(
            itemIDs: [], mode: .shuffled, previous: nil, generator: &rng
        )
        XCTAssertEqual(order, [])
    }

    // MARK: resume

    func testResumeAtBookmark() {
        let result = StudyLogic.resume(
            storedOrder: ["a", "b", "c", "d"],
            bookmarkID: "c",
            currentIDs: ["a", "b", "c", "d"]
        )
        XCTAssertEqual(result?.order, ["a", "b", "c", "d"])
        XCTAssertEqual(result?.index, 2)
    }

    func testResumeWithoutBookmarkStartsAtFirstCard() {
        let result = StudyLogic.resume(
            storedOrder: ["a", "b", "c"],
            bookmarkID: nil,
            currentIDs: ["a", "b", "c"]
        )
        XCTAssertEqual(result?.order, ["a", "b", "c"])
        XCTAssertEqual(result?.index, 0)
    }

    func testResumeAfterBookmarkRemovedStartsAfterItsOldPosition() {
        // Bookmark "b" was removed by a content update; resume at the first
        // surviving card at or after b's old position.
        let result = StudyLogic.resume(
            storedOrder: ["a", "b", "c", "d"],
            bookmarkID: "b",
            currentIDs: ["a", "c", "d"]
        )
        XCTAssertEqual(result?.order, ["a", "c", "d"])
        XCTAssertEqual(result?.index, 1) // "c"
    }

    func testResumeFiltersRemovedCardsOutOfOrder() {
        let result = StudyLogic.resume(
            storedOrder: ["a", "b", "c", "d"],
            bookmarkID: "d",
            currentIDs: ["b", "d"] // a and c removed
        )
        XCTAssertEqual(result?.order, ["b", "d"])
        XCTAssertEqual(result?.index, 1) // "d"
    }

    func testResumeWithNoStoredOrderReturnsNil() {
        XCTAssertNil(StudyLogic.resume(storedOrder: nil, bookmarkID: "a", currentIDs: ["a"]))
        XCTAssertNil(StudyLogic.resume(storedOrder: [], bookmarkID: nil, currentIDs: ["a"]))
    }

    func testResumeWhenAllCardsRemovedReturnsNil() {
        XCTAssertNil(StudyLogic.resume(
            storedOrder: ["a", "b"],
            bookmarkID: "a",
            currentIDs: ["c"]
        ))
    }

    // MARK: PackProgress.intersecting

    func testIntersectingDropsStaleIDsAndClearsDeadBookmark() {
        var progress = PackProgress()
        progress.studiedIDs = ["a", "b", "gone"]
        progress.bookmarkID = "gone"
        progress.passOrder = ["a", "gone", "c"]

        let cleaned = progress.intersecting(currentIDs: ["a", "b", "c"])
        XCTAssertEqual(cleaned.studiedIDs, ["a", "b"])
        XCTAssertNil(cleaned.bookmarkID)
        XCTAssertEqual(cleaned.passOrder, ["a", "c"])
    }

    func testIntersectingKeepsValidProgressIntact() {
        var progress = PackProgress()
        progress.studiedIDs = ["a"]
        progress.bookmarkID = "b"
        progress.passOrder = ["a", "b"]

        let cleaned = progress.intersecting(currentIDs: ["a", "b", "c"])
        XCTAssertEqual(cleaned, progress)
    }

    func testIntersectingWithEverythingRemovedClearsPass() {
        var progress = PackProgress()
        progress.studiedIDs = ["a"]
        progress.passOrder = ["a", "b"]
        progress.bookmarkID = "a"

        let cleaned = progress.intersecting(currentIDs: ["z"])
        XCTAssertEqual(cleaned.studiedIDs, [])
        XCTAssertNil(cleaned.passOrder)
        XCTAssertNil(cleaned.bookmarkID)
    }
}