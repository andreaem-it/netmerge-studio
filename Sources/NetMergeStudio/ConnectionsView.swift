import NetMergeCore
import SwiftUI

struct ConnectionsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var selection: String?

    private var selectedInterface: NetworkInterface? {
        model.activeInterfaces.first(where: { $0.name == selection }) ?? model.activeInterfaces.first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Connessioni").font(.system(size: 28, weight: .semibold, design: .rounded))
                Text("Confronta i link, poi regola il collegamento selezionato.").foregroundStyle(.secondary)
            }
            HSplitView {
                SectionSurface {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Link Internet attivi").font(.headline)
                        List(model.activeInterfaces, selection: $selection) { item in
                            HStack(spacing: 10) {
                                StatusDot(color: item.isUp ? StudioTheme.healthy : .secondary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.displayName).fontWeight(.medium)
                                    Text("\(item.name) · \(item.kind.label)").font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text("↓ \(item.downloadBytesPerSecond.networkRate)").foregroundStyle(StudioTheme.inbound)
                                    Text("↑ \(item.uploadBytesPerSecond.networkRate)").foregroundStyle(StudioTheme.outbound)
                                }.font(.caption).monospacedDigit()
                                QualityReadout(quality: model.quality(for: item.name), compact: true)
                                    .frame(width: 94, alignment: .leading)
                            }
                            .padding(.vertical, 5)
                            .tag(item.name)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(item.displayName), \(item.isUp ? "attiva" : "non attiva")")
                            .accessibilityValue("download \(item.downloadBytesPerSecond.networkRate), upload \(item.uploadBytesPerSecond.networkRate)")
                        }
                        .listStyle(.inset)
                    }
                }
                .frame(minWidth: 320, idealWidth: 380, maxHeight: .infinity, alignment: .top)

                if let item = selectedInterface {
                    ConnectionInspector(item: item).id(item.id).frame(minWidth: 390, idealWidth: 470)
                } else {
                    ContentUnavailableView(
                        "Nessun link Internet attivo",
                        systemImage: "network.slash",
                        description: Text("Wi-Fi, Ethernet e tethering compaiono qui solo quando hanno una route predefinita.")
                    )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .padding(26)
        .navigationTitle("Connessioni")
        .onAppear { selection = selection ?? model.activeInterfaces.first?.name }
    }
}

private struct ConnectionInspector: View {
    @EnvironmentObject private var model: AppModel
    let item: NetworkInterface
    @State private var weight = 1.0
    @State private var limit = 0.0
    @State private var appliedWeight = 1.0
    @State private var appliedLimit = 0.0
    @State private var didApply = false

    private var included: Bool { model.configuration.includedInterfaces.isEmpty || model.configuration.includedInterfaces.contains(item.name) }
    private var isDirty: Bool { weight != appliedWeight || limit != appliedLimit }

    var body: some View {
        SectionSurface {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.displayName).font(.title2.weight(.semibold))
                        Text("\(item.name) · \(item.kind.label)").font(.callout.monospaced()).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Label(item.isUp ? "Attiva" : "Non attiva", systemImage: item.isUp ? "checkmark.circle.fill" : "minus.circle")
                        .foregroundStyle(item.isUp ? StudioTheme.healthy : .secondary)
                }
                HStack(spacing: 24) {
                    Measurement(label: "DOWNLOAD", value: item.downloadBytesPerSecond.networkRate, color: StudioTheme.inbound)
                    Measurement(label: "UPLOAD", value: item.uploadBytesPerSecond.networkRate, color: StudioTheme.outbound)
                }
                qualitySection
                Divider()
                Toggle("Usa per l’aggregazione", isOn: Binding(get: { included }, set: { model.toggleInterface(item.name, included: $0) }))
                Text("La selezione e il peso entrano in vigore al prossimo riavvio del motore.").font(.caption).foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 8) {
                    HStack { Text("Peso statico").fontWeight(.medium); Spacer(); Text(weight.formatted(.number.precision(.fractionLength(1)))).monospacedDigit() }
                    Slider(value: $weight, in: 0.1...10, step: 0.1).tint(StudioTheme.inbound)
                }
                VStack(alignment: .leading, spacing: 8) {
                    HStack { Text("Limite complessivo").fontWeight(.medium); Spacer(); Text(limit == 0 ? "Illimitato" : "\(Int(limit)) Mbit/s").monospacedDigit() }
                    Slider(value: $limit, in: 0...1000, step: 5).tint(StudioTheme.outbound)
                }
                HStack {
                    Button("Applica modifiche") {
                        model.configuration.weights[item.name] = weight
                        model.applyLimit(name: item.name, value: limit)
                        appliedWeight = weight; appliedLimit = limit; didApply = true
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!isDirty)
                    if didApply && !isDirty { Label("Applicate", systemImage: "checkmark").font(.callout).foregroundStyle(StudioTheme.healthy) }
                    Spacer()
                }
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .onAppear {
            synchronizeConfiguration()
        }
        .onChange(of: model.configuration) { _, _ in synchronizeConfiguration() }
    }

    private var qualitySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Qualità del collegamento").fontWeight(.medium)
                Spacer()
                QualityReadout(quality: model.quality(for: item.name))
            }
            if let quality = model.quality(for: item.name) {
                Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 5) {
                    GridRow {
                        Text("Latenza").foregroundStyle(.secondary)
                        Text(quality.latencyMilliseconds.map { "\($0.formatted(.number.precision(.fractionLength(1)))) ms" } ?? "Non disponibile").monospacedDigit()
                        Text("Jitter").foregroundStyle(.secondary)
                        Text(quality.jitterMilliseconds.map { "\($0.formatted(.number.precision(.fractionLength(1)))) ms" } ?? "Non disponibile").monospacedDigit()
                    }
                    GridRow {
                        Text("Perdita").foregroundStyle(.secondary)
                        Text("\(quality.packetLossPercent.formatted(.number.precision(.fractionLength(1))))%").monospacedDigit()
                        Text("Aggiornata").foregroundStyle(.secondary)
                        Text(quality.measuredAt.formatted(date: .omitted, time: .standard)).monospacedDigit()
                    }
                }
                .font(.caption)
            } else {
                Text("La prima misurazione reale richiede alcuni secondi.").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func synchronizeConfiguration() {
        weight = model.configuration.weights[item.name] ?? 1
        limit = model.configuration.limitsMbps[item.name] ?? 0
        appliedWeight = weight
        appliedLimit = limit
        didApply = false
    }
}

private struct Measurement: View {
    let label: String; let value: String; let color: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.caption2.weight(.semibold)).tracking(0.8).foregroundStyle(.secondary)
            Text(value).font(.system(.title3, design: .rounded, weight: .semibold)).monospacedDigit().foregroundStyle(color)
        }
    }
}
