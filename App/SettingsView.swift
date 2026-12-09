import SwiftUI
import WidgetKit

struct SettingsView: View {
    @State private var level: Level = .beginner
    @State private var showsPronunciation = true
    @State private var knownCount = 0
    @State private var streak = 0

    private var widgetSummary: String {
        let progress = ProgressStore.shared
        let count = progress.widgetActivePackIDs.count
        let total = PackStore.shared.packs.count
        let content = count == total ? "All packs" : "\(count) packs"
        return "\(content) · \(progress.widgetCadence.label)"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    NavigationLink {
                        WidgetConfigView()
                    } label: {
                        HStack {
                            Label("Widget", systemImage: "rectangle.on.rectangle")
                            Spacer()
                            Text(widgetSummary)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                } footer: {
                    Text("Content and update frequency of your lock screen card.")
                }

                Section("Learning") {
                    Picker("Level", selection: $level) {
                        ForEach(Level.allCases) { level in
                            Text(level.label).tag(level)
                        }
                    }
                    .onChange(of: level) { _, newValue in
                        ProgressStore.shared.level = newValue
                        WidgetRefresh.reloadCard()
                    }
                    Toggle("Show pronunciation", isOn: $showsPronunciation)
                        .onChange(of: showsPronunciation) { _, newValue in
                            ProgressStore.shared.showsPronunciation = newValue
                            WidgetRefresh.reloadCard()
                        }
                }

                Section("Progress") {
                    LabeledContent("Items known", value: "\(knownCount)")
                    LabeledContent("Current streak", value: "\(streak) day(s)")
                }

                Section {
                    Text("WakeDeck is free forever. No account, no subscription, no ads — everything works offline.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
        }
        .onAppear {
            level = ProgressStore.shared.level
            showsPronunciation = ProgressStore.shared.showsPronunciation
            knownCount = ProgressStore.shared.knownItemIDs.count
            streak = ProgressStore.shared.streakCount
        }
    }
}