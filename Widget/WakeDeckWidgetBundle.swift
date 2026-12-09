import WidgetKit
import SwiftUI

@main
struct WakeDeckWidgetBundle: WidgetBundle {
    var body: some Widget {
        DailyWordWidget()
        DailyExampleWidget()
    }
}