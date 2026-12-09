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
        static let streakCount = "streakCount"
        static let lastVisitDay = "lastVisitDay"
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

    // MARK: Preferences

    var level: Level {
        get { Level(rawValue: defaults.integer(forKey: Key.level)) ?? .beginner }
        set { defaults.set(newValue.rawValue, forKey: Key.level) }
    }

    var showsPronunciation: Bool {
        get { defaults.object(forKey: Key.showsPronunciation) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Key.showsPronunciation) }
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