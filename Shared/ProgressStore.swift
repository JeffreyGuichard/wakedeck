import Foundation

/// Shared user progress, stored in an App Group so the app and the widget
/// extension see the same data. Deliberately backend-free.
final class ProgressStore {
    static let shared = ProgressStore()

    static let appGroupID = "group.com.jeffreyguichard.hangul-lockscreen"

    private let defaults: UserDefaults

    private enum Key {
        static let knownWords = "knownWordIDs"
        static let level = "currentLevel"
        static let showsRomanization = "showsRomanization"
        static let streakCount = "streakCount"
        static let lastVisitDay = "lastVisitDay"
    }

    private init() {
        defaults = UserDefaults(suiteName: Self.appGroupID) ?? .standard
    }

    // MARK: Known words

    var knownWordIDs: Set<String> {
        get { Set(defaults.stringArray(forKey: Key.knownWords) ?? []) }
        set { defaults.set(Array(newValue), forKey: Key.knownWords) }
    }

    func markKnown(_ id: String) {
        var ids = knownWordIDs
        ids.insert(id)
        knownWordIDs = ids
    }

    // MARK: Preferences

    var level: Level {
        get {
            guard
                let raw = defaults.string(forKey: Key.level),
                let level = Level(rawValue: Int(raw) ?? 1)
            else { return .a1 }
            return level
        }
        set { defaults.set(String(newValue.rawValue), forKey: Key.level) }
    }

    var showsRomanization: Bool {
        get { defaults.object(forKey: Key.showsRomanization) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Key.showsRomanization) }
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