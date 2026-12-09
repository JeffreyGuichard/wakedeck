import SwiftUI
import WidgetKit

/// Dedicated widget configuration screen: live preview + multi-select pack
/// content + cadence. Replaces the old inline Settings pickers.
struct WidgetConfigView: View {
    @State private var selectedPackIDs: Set<String> = []
    @State private var cadence: Cadence = .daily
    @State private var revealsEnabled = false
    @State private var previewCard: CardEngine.Card?
    @State private var showsPronunciation = true

    private var packs: [StudyPack] { PackStore.shared.packs }

    var body: some View {
        List {
            Section {
                WidgetPreviewCard(card: previewCard,
                                  showsPronunciation: showsPronunciation)
                    .listRowInsets(EdgeInsets())
                    .padding(.vertical, 8)
            } footer: {
                Text("Live preview of your lock screen card.")
            }

            Section {
                ForEach(packs) { pack in
                    contentRow(pack)
                }
            } header: {
                Text("Content")
            } footer: {
                Text("Your card rotates through the selected packs. At least one must stay selected.")
            }

            Section {
                ForEach(Cadence.allCases) { option in
                    cadenceRow(option)
                }
            } header: {
                Text("Cadence")
            } footer: {
                Text("iOS decides when widgets actually refresh and may defer frequent updates to save battery — fast cadences are best-effort.")
            }

            Section {
                Toggle("Tap to reveal", isOn: $revealsEnabled)
            } header: {
                Text("Interaction")
            } footer: {
                Text("Show the term first and tap Reveal on the widget to check yourself. Next always moves to the next card.")
            }
        }
        .navigationTitle("Widget")
        .onChange(of: revealsEnabled) { _, newValue in
            ProgressStore.shared.revealsEnabled = newValue
            WidgetRefresh.reloadCard()
        }
        .onAppear {
            let progress = ProgressStore.shared
            selectedPackIDs = Set(progress.widgetActivePackIDs)
            cadence = progress.widgetCadence
            revealsEnabled = progress.revealsEnabled
            showsPronunciation = progress.showsPronunciation
            refreshPreview()
        }
    }

    // MARK: Rows

    @ViewBuilder
    private func contentRow(_ pack: StudyPack) -> some View {
        let isSelected = selectedPackIDs.contains(pack.id)
        Button {
            toggle(pack)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: pack.subject.symbolName)
                    .font(.title3)
                    .frame(width: 28)
                    .foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text(pack.title)
                    Text("\(PackStore.shared.items(packID: pack.id).count) cards · \(pack.subject.label)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
            }
        }
        .foregroundStyle(.primary)
    }

    @ViewBuilder
    private func cadenceRow(_ option: Cadence) -> some View {
        Button {
            cadence = option
            ProgressStore.shared.widgetCadence = option
            refreshPreview()
            WidgetRefresh.reloadCard()
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(option.label)
                    Text(option.detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if cadence == option {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                        .fontWeight(.semibold)
                }
            }
        }
        .foregroundStyle(.primary)
    }

    // MARK: Actions

    private func toggle(_ pack: StudyPack) {
        var next = selectedPackIDs
        if next.contains(pack.id) {
            guard next.count > 1 else { return } // keep at least one selected
            next.remove(pack.id)
        } else {
            next.insert(pack.id)
        }
        selectedPackIDs = next

        // If everything is selected, store "all packs" (empty list) so
        // newly added packs join the rotation automatically.
        ProgressStore.shared.widgetPackIDs =
            next.count == packs.count ? [] : Array(next)
        refreshPreview()
        WidgetRefresh.reloadCard()
    }

    private func refreshPreview() {
        previewCard = CardEngine.currentCard(
            level: ProgressStore.shared.level,
            knownIDs: ProgressStore.shared.knownItemIDs,
            activePackIDs: selectedPackIDs.isEmpty
                ? ProgressStore.shared.widgetActivePackIDs
                : Array(selectedPackIDs),
            cadence: cadence
        )
    }
}

/// App-side rendering of the widget card for the config preview. Mirrors
/// CardEntryView's small layout (kept here to avoid pulling WidgetKit view
/// modifiers into the app target).
struct WidgetPreviewCard: View {
    let card: CardEngine.Card?
    let showsPronunciation: Bool

    var body: some View {
        HStack {
            Spacer()
            VStack(spacing: 8) {
                if let card {
                    Label(card.pack.title, systemImage: card.pack.subject.symbolName)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(card.item.term)
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .minimumScaleFactor(0.4)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                    if let pronunciation = card.item.pronunciation, showsPronunciation {
                        Text(pronunciation)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Text(card.item.definition)
                        .font(.footnote.weight(.medium))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                } else {
                    Text("No card available")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding()
            .frame(width: 170, height: 170)
            .background(.quaternary.opacity(0.5),
                        in: RoundedRectangle(cornerRadius: 24))
            Spacer()
        }
    }
}