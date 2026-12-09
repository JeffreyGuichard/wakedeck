import Foundation

/// How a study pass sequences a pack's cards.
enum StudyOrderMode: String, Codable, CaseIterable, Identifiable {
    /// Follow the authored (bundled) order.
    case authored
    /// A saved permutation; each pass deals every card once.
    case shuffled

    var id: String { rawValue }

    var label: String {
        switch self {
        case .authored: return "In order"
        case .shuffled: return "Shuffle"
        }
    }
}

/// Per-pack study progress. Stored in the App Group, deliberately separate
/// from pack files so progress survives content updates and re-installs.
struct PackProgress: Codable, Equatable {
    /// Distinct item IDs the learner has studied — the exposure count.
    /// Ordered by first study; duplicates never stored.
    var studiedIDs: [String] = []
    /// Current card of the active pass, or nil when no pass is active.
    var bookmarkID: String?
    /// The learner's remembered order preference for the next pass.
    var orderMode: StudyOrderMode = .authored
    /// Saved card order of the current/last pass. Shuffled passes persist
    /// their permutation so a resumed pass is identical card-for-card.
    var passOrder: [String]?

    /// Drop IDs that no longer exist in the pack (content update). Keeps
    /// studied count honest and makes bookmarks/order safe to consume.
    func intersecting(currentIDs: Set<String>) -> PackProgress {
        var copy = self
        copy.studiedIDs = studiedIDs.filter { currentIDs.contains($0) }
        if let bookmarkID, !currentIDs.contains(bookmarkID) {
            copy.bookmarkID = nil
        }
        if let passOrder {
            let filtered = passOrder.filter { currentIDs.contains($0) }
            copy.passOrder = filtered.isEmpty ? nil : filtered
        }
        return copy
    }
}

/// Pure pass/order logic — no storage, no UI. Everything here is unit-testable
/// (see WakeDeckTests). Keep new study logic in this shape.
enum StudyLogic {
    /// Resolve the card order for a new pass.
    ///
    /// - authored: bundle order as-is.
    /// - shuffled: a permutation of `itemIDs` that differs from `previous`
    ///   whenever at least two cards can move (consecutive passes must not be
    ///   identical, per the study plan).
    static func resolvePassOrder<G: RandomNumberGenerator>(
        itemIDs: [String],
        mode: StudyOrderMode,
        previous: [String]?,
        generator: inout G
    ) -> [String] {
        switch mode {
        case .authored:
            return itemIDs
        case .shuffled:
            var order = itemIDs.shuffled(using: &generator)
            if order == previous, order.count >= 2 {
                // Deal a different order than the last pass.
                order.swapAt(0, 1)
            }
            return order
        }
    }

    /// Resume a stored pass against the pack's current contents.
    ///
    /// Returns the surviving order and the index to resume at, or nil when
    /// there is no resumable pass. If the bookmarked card was removed by a
    /// content update, resumes at the first surviving card at or after the
    /// bookmark's old position.
    static func resume(
        storedOrder: [String]?,
        bookmarkID: String?,
        currentIDs: Set<String>
    ) -> (order: [String], index: Int)? {
        guard let storedOrder, !storedOrder.isEmpty else { return nil }
        let order = storedOrder.filter { currentIDs.contains($0) }
        guard !order.isEmpty else { return nil }

        if let bookmarkID, let oldIndex = storedOrder.firstIndex(of: bookmarkID) {
            // First surviving card at or after the bookmark's old position.
            for (newIndex, id) in order.enumerated() {
                if let position = storedOrder.firstIndex(of: id), position >= oldIndex {
                    return (order, newIndex)
                }
            }
        }
        // No bookmark (or everything after it vanished): start of the pass.
        return (order, 0)
    }
}