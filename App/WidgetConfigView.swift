import SwiftUI

/// Dedicated widget configuration screen: live preview + content selection
/// + cadence. Replaces the old inline Settings pickers and pack toggles.
struct WidgetConfigView: View {
    @State private var widgetPackID: String? // nil = rotate across packs
    @State private var cadence: Cadence = .daily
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

            Section("Content") {
                contentRow(
                    title: "Rotate across packs",
                    subtitle: "A different pack each \(cadence == .daily ? "day" : "hour")",
                    symbolName: "square.3.layers.3d",
                    selection: nil
                )
                ForEach(packs) { pack in
                    contentRow(
                        title: pack.title,
                        subtitle: "\(PackStore.shared.items(packID: pack.id).count) cards · \(pack.subject.label)",
                        symbolName: pack.subject.symbolName,
                        selection: pack.id
                    )
                }
            }

            Section("Cadence") {
                cadenceRow(
                    title: "Daily",
                    subtitle: "A new card every morning",
                    value: .daily
                )
                cadenceRow(
                    title: "Hourly",
                    subtitle: "A new card every hour (iOS may defer updates)",
                    value: .hourly
                )
            }
        }
        .navigationTitle("Widget")
        .onAppear {
            let progress = ProgressStore.shared
            widgetPackID = progress.widgetPackID
            cadence = progress.widgetCadence
            showsPronunciation = progress.showsPronunciation
            refreshPreview()
        }
    }

    // MARK: Rows

    @ViewBuilder
    private func contentRow(title: String, subtitle: String, symbolName: String,
                            selection: String?) -> some View {
        Button {
            widgetPackID = selection
            ProgressStore.shared.widgetPackID = selection
            refreshPreview()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: symbolName)
                    .font(.title3)
                    .frame(width: 28)
                    .foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if widgetPackID == selection {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                        .fontWeight(.semibold)
                }
            }
        }
        .foregroundStyle(.primary)
    }

    @ViewBuilder
    private func cadenceRow(title: String, subtitle: String,
                            value: Cadence) -> some View {
        Button {
            cadence = value
            ProgressStore.shared.widgetCadence = value
            refreshPreview()
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if cadence == value {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                        .fontWeight(.semibold)
                }
            }
        }
        .foregroundStyle(.primary)
    }

    private func refreshPreview() {
        previewCard = CardEngine.currentCard(
            level: ProgressStore.shared.level,
            knownIDs: ProgressStore.shared.knownItemIDs,
            activePackIDs: widgetPackID.map { [$0] }
                ?? ProgressStore.shared.effectiveActivePackIDs,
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