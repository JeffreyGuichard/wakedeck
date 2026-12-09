import Foundation

/// A single vocabulary entry shipped in the app bundle.
struct VocabularyWord: Codable, Identifiable, Hashable {
    struct Example: Codable, Hashable {
        let hangul: String
        let translation: String
    }

    let id: String
    let hangul: String
    let romanization: String
    let meaning: String
    let level: Level
    let example: Example?
}

/// CEFR-style learning levels, ordered easy -> hard.
enum Level: Int, Codable, CaseIterable, Identifiable {
    case a1 = 1
    case a2 = 2
    case b1 = 3
    case b2 = 4

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .a1: return "Beginner (A1)"
        case .a2: return "Elementary (A2)"
        case .b1: return "Intermediate (B1)"
        case .b2: return "Upper-Int. (B2)"
        }
    }
}