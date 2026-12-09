import WidgetKit

/// Widget timelines are batched (see TimelineScheduler), so the widget only
/// picks up changes when the app explicitly asks for a fresh timeline.
/// Call this whenever anything that affects the card changes.
enum WidgetRefresh {
    static func reloadCard() {
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.card)
    }
}