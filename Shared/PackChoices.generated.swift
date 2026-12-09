// GENERATED FILE — do not edit.
// Regenerate with: python3 tools/pack_tool.py gen-intents

import AppIntents
import Foundation

/// Widget configuration choices, one per study pack (plus "all packs").
enum PackChoice: String, AppEnum, CaseIterable, Identifiable {
    case all
    case esA1 = "es-a1"
    case anatomyBasics = "anatomy-basics"
    case geographyBasics = "geography-basics"
    case koA1 = "ko-a1"

    var id: String { rawValue }

    /// The study pack id this choice maps to, or nil for "all packs".
    var packID: String? {
        self == .all ? nil : rawValue
    }

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Study Pack"

    static var caseDisplayRepresentations: [PackChoice: DisplayRepresentation] = [
        .all: "All packs (daily rotation)",
        .esA1: "Spanish A1",
        .anatomyBasics: "Basic Anatomy",
        .geographyBasics: "Geography Basics",
        .koA1: "Korean A1",
    ]
}

/// Per-widget configuration: choose which pack this widget instance shows.
struct PackSelectionIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Study Pack"
    static var description = IntentDescription("Pick the study pack for this widget.")

    @Parameter(title: "Study Pack", default: .all)
    var pack: PackChoice
}
