import Foundation

/// The subject area a study pack covers. Extensible: new domains just add cases
/// (or use `.general`) without touching the engine.
enum Subject: String, Codable, CaseIterable, Identifiable {
    case language
    case anatomy
    case geography
    case general

    var id: String { rawValue }

    var label: String {
        switch self {
        case .language: return "Language"
        case .anatomy: return "Anatomy"
        case .geography: return "Geography"
        case .general: return "General"
        }
    }

    var symbolName: String {
        switch self {
        case .language: return "character.bubble"
        case .anatomy: return "heart.text.square"
        case .geography: return "globe.asia.australia"
        case .general: return "sparkles"
        }
    }
}

/// Difficulty levels, shared by all packs. For language packs these map to
/// CEFR (A1–B2); for other domains they're plain difficulty tiers.
enum Level: Int, Codable, CaseIterable, Identifiable {
    case beginner = 1
    case elementary = 2
    case intermediate = 3
    case advanced = 4

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .beginner: return "Beginner"
        case .elementary: return "Elementary"
        case .intermediate: return "Intermediate"
        case .advanced: return "Advanced"
        }
    }
}

/// A study pack: a bundle of items on one subject, e.g. "Spanish A1"
/// or "Basic Anatomy". Packs are the unit users enable/disable/combine.
struct StudyPack: Codable, Identifiable, Hashable {
    let id: String            // e.g. "es-a1", "anatomy-basics"
    let title: String
    let subject: Subject
    /// ISO language code, only for language packs (e.g. "es", "ko").
    let language: String?
    /// Whether items carry a pronunciation (romanization, IPA, ...) worth showing.
    let showsPronunciation: Bool
}

/// One learnable unit. Deliberately script- and domain-neutral:
/// `term` is Hangul, a Spanish word, "femur", or the Amazon.
struct StudyItem: Codable, Identifiable, Hashable {
    struct Example: Codable, Hashable {
        let text: String        // sentence using the term
        /// English gloss for language packs; omitted for English-language
        /// knowledge packs (anatomy, geography, ...).
        let translation: String?
    }

    let id: String
    let term: String            // the thing being learned
    let pronunciation: String?  // romanization / IPA; nil when not applicable
    let definition: String
    let level: Level
    let example: Example?
}

/// On-disk shape of a pack file in Resources/packs/.
struct PackFile: Codable {
    let pack: StudyPack
    let items: [StudyItem]
}