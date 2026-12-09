import Foundation

/// Shared user progress and preferences, stored in an App Group so the app
/// and the widget extension see the same data. Deliberately backend-free.
final class ProgressStore {
    static let shared = ProgressStore()

    static let appGroupID = "group.com.jeffreyguichard.wakedeck"

    private let defaults: UserDefaults

    private enum Key {
        static let knownItems = "knownItemIDs"
        static let level = "currentLevel"
        static let showsPronunciation = "showsPronunciation"
        static let activePackIDs = "activePackIDs"
        static let widgetPackIDs = "widgetPackIDs"
        static let widgetCadence = "widgetCadence"
        static let revealsEnabled = "revealsEnabled"
        static let manualAdvanceDay = "manualAdvanceDay"
        static let manualAdvanceCount = "manualAdvanceCount"
        static let revealedSlot = "revealedSlot"
        static let revealedCardID = "revealedCardID"
        static let streakCount = "streakCount"
        static let lastVisitDay = "lastVisitDay"
        static let packProgress = "packProgress"
    }

    private init() {
        defaults = UserDefaults(suiteName: Self.appGroupID) ?? .standard
    }

    // MARK: Known items

    var knownItemIDs: Set<String> {
        get { Set(defaults.stringArray(forKey: Key.knownItems) ?? []) }
        set { defaults.set(Array(newValue), forKey: Key.knownItems) }
    }

    func markKnown(_ id: String) {
        var ids = knownItemIDs
        ids.insert(id)
        knownItemIDs = ids
    }

    // MARK: Packs

    /// Selected pack ids. Empty means "all packs" (the default).
    var activePackIDs: [String] {
        get { defaults.stringArray(forKey: Key.activePackIDs) ?? [] }
        set { defaults.set(newValue, forKey: Key.activePackIDs) }
    }

    var effectiveActivePackIDs: [String] {
        let active = activePackIDs
        return active.isEmpty ? PackStore.shared.packs.map(\.id) : active
    }

    // MARK: Widget configuration

    /// Packs the widget serves. Empty means "all packs" — stored that way
    /// when the selection covers everything, so newly added packs join the
    /// rotation automatically.
    var widgetPackIDs: [String] {
        get { defaults.stringArray(forKey: Key.widgetPackIDs) ?? [] }
        set { defaults.set(newValue.isEmpty ? nil : newValue, forKey: Key.widgetPackIDs) }
    }

    var widgetCadence: Cadence {
        get {
            guard let raw = defaults.string(forKey: Key.widgetCadence),
                  let cadence = Cadence(rawValue: raw) else { return .daily }
            return cadence
        }
        set { defaults.set(newValue.rawValue, forKey: Key.widgetCadence) }
    }

    /// Pack ids the widget should draw from, given its configuration.
    /// Resolves "all packs", drops ids of packs that no longer exist, and
    /// falls back to all packs if the selection became empty.
    var widgetActivePackIDs: [String] {
        let all = PackStore.shared.packs.map(\.id)
        guard !widgetPackIDs.isEmpty else { return all }
        let valid = widgetPackIDs.filter { all.contains($0) }
        return valid.isEmpty ? all : valid
    }

    // MARK: Widget study session (Reveal / Next)

    /// Tap-to-reveal setting. Default off: term and meaning show together.
    var revealsEnabled: Bool {
        get { defaults.object(forKey: Key.revealsEnabled) as? Bool ?? false }
        set { defaults.set(newValue, forKey: Key.revealsEnabled) }
    }

    /// Manual advance count for Next taps, scoped to a day. A new day
    /// starts over at zero.
    func currentManualAdvance(day: Int) -> Int {
        defaults.integer(forKey: Key.manualAdvanceDay) == day
            ? defaults.integer(forKey: Key.manualAdvanceCount)
            : 0
    }

    /// Record a Next tap: advance within today's pool and clear any
    /// revealed answer (the new card starts hidden).
    func registerNext(day: Int) {
        let count = currentManualAdvance(day: day) + 1
        defaults.set(count, forKey: Key.manualAdvanceCount)
        defaults.set(day, forKey: Key.manualAdvanceDay)
        defaults.removeObject(forKey: Key.revealedSlot)
        defaults.removeObject(forKey: Key.revealedCardID)
    }

    /// Bind the revealed answer to the current slot and card: it stays
    /// visible through refreshes, but a new slot or card hides it again.
    func reveal(cardID: String, slot: Int) {
        defaults.set(slot, forKey: Key.revealedSlot)
        defaults.set(cardID, forKey: Key.revealedCardID)
    }

    func isRevealed(cardID: String, slot: Int) -> Bool {
        defaults.object(forKey: Key.revealedSlot) as? Int == slot
            && defaults.string(forKey: Key.revealedCardID) == cardID
    }

    // MARK: Preferences

    var level: Level {
        get { Level(rawValue: defaults.integer(forKey: Key.level)) ?? .beginner }
        set { defaults.set(newValue.rawValue, forKey: Key.level) }
    }

    var showsPronunciation: Bool {
        get { defaults.object(forKey: Key.showsPronunciation) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Key.showsPronunciation) }
    }

    // MARK: Per-pack study progress

    private var packProgressMap: [String: PackProgress] {
        get {
            guard
                let data = defaults.data(forKey: Key.packProgress),
                let map = try? JSONDecoder().decode([String: PackProgress].self, from: data)
            else { return [:] }
            return map
        }
        set {
            defaults.set(try? JSONEncoder().encode(newValue), forKey: Key.packProgress)
        }
    }

    /// Progress for a pack, filtered to the pack's current item IDs.
    func packProgress(_ packID: String, currentIDs: Set<String>) -> PackProgress {
        packProgressMap[packID]?.intersecting(currentIDs: currentIDs) ?? PackProgress()
    }

    func savePackProgress(_ progress: PackProgress, for packID: String) {
        var map = packProgressMap
        map[packID] = progress
        packProgressMap = map
    }

    /// Begin a fresh pass for a pack: resolve the order (shuffle if requested,
    /// avoiding an exact repeat of the last pass), bookmark the first card,
    /// and remember the mode for the next pass. Returns the resolved order.
    @discardableResult
    func beginPass(packID: String, mode: StudyOrderMode, itemIDs: [String]) -> [String] {
        var progress = packProgressMap[packID] ?? PackProgress()
        progress.orderMode = mode
        var generator = SystemRandomNumberGenerator()
        let order = StudyLogic.resolvePassOrder(
            itemIDs: itemIDs,
            mode: mode,
            previous: progress.passOrder,
            generator: &generator
        )
        progress.passOrder = order
        progress.bookmarkID = order.first
        savePackProgress(progress, for: packID)
        return order
    }

    /// Record a card as studied (exposure). Duplicates are ignored.
    func markStudied(packID: String, itemID: String) {
        var progress = packProgressMap[packID] ?? PackProgress()
        if !progress.studiedIDs.contains(itemID) {
            progress.studiedIDs.append(itemID)
        }
        savePackProgress(progress, for: packID)
    }

    /// Move the pass bookmark (nil clears it — e.g. when a pass finishes).
    func setBookmark(packID: String, itemID: String?) {
        var progress = packProgressMap[packID] ?? PackProgress()
        progress.bookmarkID = itemID
        savePackProgress(progress, for: packID)
    }

    // MARK: Streak

    /// Call once per day when the app is opened.
    func registerVisit(today: Date = Date()) {
        let calendar = Calendar.current
        let todayDay = calendar.startOfDay(for: today)
        let lastDay = defaults.object(forKey: Key.lastVisitDay) as? Date

        if let lastDay {
            let daysApart = calendar.dateComponents([.day], from: lastDay, to: todayDay).day ?? 0
            switch daysApart {
            case 1:
                defaults.set(streakCount + 1, forKey: Key.streakCount)
            case 0:
                return // already counted today
            default:
                defaults.set(1, forKey: Key.streakCount) // streak broken
            }
        } else {
            defaults.set(1, forKey: Key.streakCount)
        }
        defaults.set(todayDay, forKey: Key.lastVisitDay)
    }

    var streakCount: Int {
        defaults.integer(forKey: Key.streakCount)
    }
}