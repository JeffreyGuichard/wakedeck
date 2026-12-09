import SwiftUI

struct SettingsView: View {
    @State private var level: Level = .a1
    @State private var showsRomanization = true
    @State private var knownCount = 0
    @State private var streak = 0

    var body: some View {
        NavigationStack {
            Form {
                Section("Learning") {
                    Picker("Level", selection: $level) {
                        ForEach(Level.allCases) { level in
                            Text(level.label).tag(level)
                        }
                    }
                    .onChange(of: level) { _, newValue in
                        ProgressStore.shared.level = newValue
                    }
                    Toggle("Show romanization", isOn: $showsRomanization)
                        .onChange(of: showsRomanization) { _, newValue in
                            ProgressStore.shared.showsRomanization = newValue
                        }
                }
                Section("Progress") {
                    LabeledContent("Words known", value: "\(knownCount)")
                    LabeledContent("Current streak", value: "\(streak) day(s)")
                }
                Section {
                    Text("Hangul Lockscreen is free forever. No account, no subscription, no ads — everything works offline.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
        }
        .onAppear {
            level = ProgressStore.shared.level
            showsRomanization = ProgressStore.shared.showsRomanization
            knownCount = ProgressStore.shared.knownWordIDs.count
            streak = ProgressStore.shared.streakCount
        }
    }
}