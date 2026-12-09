import SwiftUI

@main
struct WakeDeckApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .onAppear { ProgressStore.shared.registerVisit() }
        }
    }
}

struct ContentView: View {
    var body: some View {
        TabView {
            TodayView()
                .tabItem { Label("Today", systemImage: "sparkles") }
            BrowseView()
                .tabItem { Label("Browse", systemImage: "square.grid.2x2") }
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
        }
    }
}