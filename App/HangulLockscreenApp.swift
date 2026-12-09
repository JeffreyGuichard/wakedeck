import SwiftUI

@main
struct HangulLockscreenApp: App {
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
                .tabItem { Label("Words", systemImage: "list.bullet") }
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
        }
    }
}