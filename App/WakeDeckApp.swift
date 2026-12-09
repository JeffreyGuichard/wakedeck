import SwiftUI

@main
struct WakeDeckApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .onAppear {
                    ProgressStore.shared.registerVisit()
                    // Refresh in case state changed while backgrounded.
                    WidgetRefresh.reloadCard()
                }
        }
    }
}

struct ContentView: View {
    var body: some View {
        TabView {
            BrowseView()
                .tabItem { Label("Study", systemImage: "square.grid.2x2") }
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
        }
    }
}