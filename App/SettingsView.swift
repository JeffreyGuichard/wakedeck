import SwiftUI

struct SettingsView: View {
    @State private var level: Level = .beginner
    @State private var showsPronunciation = true
    @State private var activePackIDs: Set<String> = []
    @State private var widgetPackID: String? // nil = rotate across enabled
    @State private var widgetCadence: Cadence = .daily
    @State private var knownCount = 0
    @State private var streak = 0

    private var allPacks: [StudyPack] { PackStore.shared.packs }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(allPacks) { pack in
                        Toggle(isOn: packBinding(pack)) {
                            Label(pack.title, systemImage: pack.subject.symbolName)
                        }
                    }
                } header: {
                    Text("Study Packs")
                } footer: {
                    Text("Packs available to the widget when its content is set to rotate, and to level filtering.")
                }

                Section {
                    Picker("Widget content", selection: $widgetPackID) {
                        Text("Enabled packs (rotate)").tag(String?.none)
                        ForEach(allPacks) { pack in
                            Text(pack.title).tag(String?.some(pack.id))
                        }
                    }
                    Picker("Cadence", selection: $widgetCadence) {
                        ForEach(Cadence.allCases) { cadence in
                            Text(cadence.label).tag(cadence)
                        }
                    }
                } header: {
                    Text("Widget")
                } footer: {
                    Text("What your lock screen card shows and how often it changes. iOS may defer the exact update moment.")
                }

                Section("Learning") {
                    Picker("Level", selection: $level) {
                        ForEach(Level.allCases) { level in
                            Text(level.label).tag(level)
                        }
                    }
                    .onChange(of: level) { _, newValue in
                        ProgressStore.shared.level = newValue
                    }
                    Toggle("Show pronunciation", isOn: $showsPronunciation)
                        .onChange(of: showsPronunciation) { _, newValue in
                            ProgressStore.shared.showsPronunciation = newValue
                        }
                }
                // Widget pickers persist on change.
                .onChange(of: widgetPackID) { _, newValue in
                    ProgressStore.shared.widgetPackID = newValue
                }
                .onChange(of: widgetCadence) { _, newValue in
                    ProgressStore.shared.widgetCadence = newValue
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
            activePackIDs = Set(ProgressStore.shared.effectiveActivePackIDs)
            widgetPackID = ProgressStore.shared.widgetPackID
            widgetCadence = ProgressStore.shared.widgetCadence
            knownCount = ProgressStore.shared.knownItemIDs.count
            streak = ProgressStore.shared.streakCount
        }
    }

    private func packBinding(_ pack: StudyPack) -> Binding<Bool> {
        Binding(
            get: { activePackIDs.contains(pack.id) },
            set: { isOn in
                if isOn {
                    activePackIDs.insert(pack.id)
                } else {
                    activePackIDs.remove(pack.id)
                }
                // Empty selection means "all packs" — keep at least one on.
                let ids = activePackIDs.isEmpty ? Set(allPacks.map(\.id)) : activePackIDs
                ProgressStore.shared.activePackIDs = Array(ids)
            }
        )
    }
}