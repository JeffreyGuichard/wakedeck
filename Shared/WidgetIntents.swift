import AppIntents
import WidgetKit

/// Buttons for the WakeDeck Card widget. They run in-place (lock screen
/// widgets authenticate the device before the intent executes) and ask for
/// a fresh timeline afterwards so the widget shows the updated state.

/// Reveal the answer (definition) for the current scheduled card, bound to
/// the current slot and card so it hides automatically on the next card.
struct RevealCardIntent: AppIntent {
    static var title: LocalizedStringResource = "Reveal"
    static var description = IntentDescription("Show the answer for the current card.")

    func perform() async throws -> some IntentResult {
        let progress = ProgressStore.shared
        let now = Date()
        let cadence = progress.widgetCadence
        let slot = CardEngine.slotIndex(for: now, cadence: cadence)
        let today = CardEngine.dayIndex(for: now)

        if let card = CardEngine.currentCard(
            date: now,
            level: progress.level,
            knownIDs: progress.knownItemIDs,
            activePackIDs: progress.widgetActivePackIDs,
            cadence: cadence,
            manualAdvance: progress.currentManualAdvance(day: today)
        ) {
            progress.reveal(cardID: card.item.id, slot: slot)
        }
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.card)
        return .result()
    }
}

/// Advance to the next card within today's schedule. Manual taps keep the
/// clock schedule: the next scheduled boundary advances from here.
struct AdvanceCardIntent: AppIntent {
    static var title: LocalizedStringResource = "Next"
    static var description = IntentDescription("Move to the next card.")

    func perform() async throws -> some IntentResult {
        let progress = ProgressStore.shared
        progress.registerNext(day: CardEngine.dayIndex(for: Date()))
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.card)
        return .result()
    }
}