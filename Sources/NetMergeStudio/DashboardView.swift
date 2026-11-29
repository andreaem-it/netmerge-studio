import Charts
import NetMergeCore
import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var model: AppModel
    @State private var chartWindow = 60.0

    private var totalHistory: [TrafficPoint] {
        let dates = Set(model.activeInterfaces.flatMap(\.history).map(\.date)).sorted()
        return dates.map { date in
            let points = model.activeInterfaces.compactMap { $0.history.first(where: { $0.date == date }) }
            return TrafficPoint(date: date, downloadBytesPerSecond: points.reduce(0) { $0 + $1.downloadBytesPerSecond }, uploadBytesPerSecond: points.reduce(0) { $0 + $1.uploadBytesPerSecond })
        }.filter { Date().timeIntervalSince($0.date) <= chartWindow }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                flowChart
                FlowTraceView(interfaces: model.activeInterfaces)
                interfaceStrip
            }
            .padding(26)
        }
        .navigationTitle("Panoramica")
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 26) {
            VStack(alignment: .leading, spacing: 5) {
                Text(model.isRunning ? "Flusso aggregato" : "In attesa del motore")
                    .font(.system(size: 28, weight: .semibold, design: .rounded))
                Text(model.isRunning ? "Net-merge distribuisce le nuove connessioni sui link idonei." : "Installa o avvia Net-merge per iniziare l’aggregazione.")
                    .foregroundStyle(.secondary)
            }
            Spacer()
            RateReadout(symbol: "arrow.down", value: model.totalDownload, color: StudioTheme.inbound, label: "Download")
            RateReadout(symbol: "arrow.up", value: model.totalUpload, color: StudioTheme.outbound, label: "Upload")
        }
    }

    private var flowChart: some View {
        SectionSurface {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Traffico in tempo reale").font(.headline)
                    Spacer()
                    Picker("Intervallo", selection: $chartWindow) {
                        Text("30 s").tag(30.0); Text("60 s").tag(60.0); Text("2 min").tag(120.0)
                    }.pickerStyle(.segmented).frame(width: 210)
                }
                HStack(spacing: 18) {
                    TrafficLegendItem(
                        label: "Download",
                        value: totalHistory.last?.downloadBytesPerSecond ?? 0,
                        color: StudioTheme.inbound
                    )
                    TrafficLegendItem(
                        label: "Upload",
                        value: totalHistory.last?.uploadBytesPerSecond ?? 0,
                        color: StudioTheme.outbound
                    )
                    Spacer()
                }
                if totalHistory.count < 2 {
                    ContentUnavailableView("Raccolta dati in corso", systemImage: "waveform", description: Text("Il grafico usa esclusivamente i contatori reali di macOS."))
                        .frame(height: 225)
                } else {
                    Chart {
                        ForEach(totalHistory) { point in
                            AreaMark(
                                x: .value("Ora", point.date),
                                y: .value("Download", point.downloadBytesPerSecond * 8 / 1_000_000)
                            )
                            .foregroundStyle(LinearGradient(colors: [StudioTheme.inbound.opacity(0.32), StudioTheme.inbound.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                            .interpolationMethod(.monotone)
                        }
                        ForEach(totalHistory) { point in
                            LineMark(
                                x: .value("Ora", point.date),
                                y: .value("Velocità", point.downloadBytesPerSecond * 8 / 1_000_000),
                                series: .value("Direzione", "Download")
                            )
                            .foregroundStyle(StudioTheme.inbound)
                            .lineStyle(.init(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                            .interpolationMethod(.monotone)
                        }
                        ForEach(totalHistory) { point in
                            LineMark(
                                x: .value("Ora", point.date),
                                y: .value("Velocità", point.uploadBytesPerSecond * 8 / 1_000_000),
                                series: .value("Direzione", "Upload")
                            )
                            .foregroundStyle(StudioTheme.outbound)
                            .lineStyle(.init(lineWidth: 2, lineCap: .round, lineJoin: .round))
                            .interpolationMethod(.monotone)
                        }
                    }
                    .chartYAxisLabel("Mbit/s")
                    .chartLegend(.hidden)
                    .chartXAxis {
                        AxisMarks(values: .automatic(desiredCount: 6)) {
                            AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [4, 5]))
                            AxisTick()
                            AxisValueLabel(format: .dateTime.minute().second())
                        }
                    }
                    .frame(height: 225)
                    .accessibilityLabel("Grafico del traffico aggregato reale: download e upload")
                    .accessibilityValue("Download \((totalHistory.last?.downloadBytesPerSecond ?? 0).networkRate), upload \((totalHistory.last?.uploadBytesPerSecond ?? 0).networkRate)")
                }
            }
        }
    }

    private var interfaceStrip: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack { Text("Link attivi").font(.headline); Spacer(); Text("\(model.activeCount)").foregroundStyle(.secondary) }
            ForEach(model.activeInterfaces) { interface in
                HStack(spacing: 14) {
                    Image(systemName: icon(for: interface.kind)).font(.title3).frame(width: 26).foregroundStyle(interface.isUp ? StudioTheme.inbound : .secondary)
                    VStack(alignment: .leading, spacing: 2) { Text(interface.displayName).fontWeight(.medium); Text(interface.name).font(.caption.monospaced()).foregroundStyle(.secondary) }
                    Spacer()
                    QualityReadout(quality: model.quality(for: interface.name), compact: true)
                        .frame(width: 108, alignment: .leading)
                    MiniRate(label: "↓", value: interface.downloadBytesPerSecond, color: StudioTheme.inbound)
                    MiniRate(label: "↑", value: interface.uploadBytesPerSecond, color: StudioTheme.outbound)
                    StatusDot(color: interface.isUp ? StudioTheme.healthy : .secondary)
                }
                .padding(.vertical, 8)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(interface.displayName), \(interface.isUp ? "attiva" : "non attiva")")
                .accessibilityValue("download \(interface.downloadBytesPerSecond.networkRate), upload \(interface.uploadBytesPerSecond.networkRate), qualità \(qualityAccessibility(interface.name))")
                if interface.id != model.activeInterfaces.last?.id { Divider() }
            }
            if model.activeInterfaces.isEmpty {
                ContentUnavailableView(
                    "Nessun link Internet attivo",
                    systemImage: "network.slash",
                    description: Text("Collega una rete con una route Internet predefinita.")
                )
            }
        }
    }

    private func icon(for kind: InterfaceKind) -> String {
        switch kind { case .wifi: "wifi"; case .ethernet: "cable.connector"; case .tethering: "iphone.gen3"; case .other: "network" }
    }

    private func qualityAccessibility(_ name: String) -> String {
        guard let quality = model.quality(for: name) else { return "in misurazione" }
        return quality.level.rawValue
    }
}

private struct TrafficLegendItem: View {
    let label: String
    let value: Double
    let color: Color

    var body: some View {
        HStack(spacing: 7) {
            Capsule().fill(color).frame(width: 18, height: 3)
            Text(label).foregroundStyle(.secondary)
            Text(value.networkRate).fontWeight(.medium).monospacedDigit()
        }
        .font(.caption)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label), \(value.networkRate)")
    }
}

private struct FlowTraceView: View {
    let interfaces: [NetworkInterface]
    private var active: [NetworkInterface] { interfaces.filter(\.isUp) }

    var body: some View {
        SectionSurface {
            VStack(alignment: .leading, spacing: 12) {
                HStack { Text("Distribuzione del flusso").font(.headline); Spacer(); Text("Totale → link attivi").font(.caption).foregroundStyle(.secondary) }
                if active.isEmpty {
                    Text("Nessun link attivo").foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 74)
                } else {
                    HStack(spacing: 0) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("AGGREGATO").font(.caption2.weight(.semibold)).tracking(0.8).foregroundStyle(.secondary)
                            Text("Traffico reale").fontWeight(.semibold)
                        }.frame(width: 132, alignment: .leading)
                        Canvas { context, size in
                            let mid = size.height / 2
                            for index in active.indices {
                                let y = size.height * (CGFloat(index) + 0.5) / CGFloat(active.count)
                                var inbound = Path(); inbound.move(to: CGPoint(x: 0, y: mid - 3)); inbound.addCurve(to: CGPoint(x: size.width, y: y - 3), control1: CGPoint(x: size.width * 0.42, y: mid - 3), control2: CGPoint(x: size.width * 0.58, y: y - 3))
                                context.stroke(inbound, with: .color(StudioTheme.inbound.opacity(0.9)), lineWidth: 2)
                                var outbound = Path(); outbound.move(to: CGPoint(x: 0, y: mid + 3)); outbound.addCurve(to: CGPoint(x: size.width, y: y + 3), control1: CGPoint(x: size.width * 0.42, y: mid + 3), control2: CGPoint(x: size.width * 0.58, y: y + 3))
                                context.stroke(outbound, with: .color(StudioTheme.outbound.opacity(0.82)), lineWidth: 1.5)
                            }
                        }.frame(minWidth: 130, minHeight: max(74, CGFloat(active.count * 30)))
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(active) { item in
                                HStack { StatusDot(color: StudioTheme.healthy); Text(item.displayName).fontWeight(.medium); Text(item.name).font(.caption.monospaced()).foregroundStyle(.secondary) }
                                    .frame(height: 20)
                            }
                        }.frame(width: 210, alignment: .leading)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Distribuzione del traffico aggregato")
        .accessibilityValue(active.map(\.displayName).joined(separator: ", "))
    }
}

private struct RateReadout: View {
    let symbol: String; let value: Double; let color: Color; let label: String
    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            HStack(spacing: 4) { Image(systemName: symbol).foregroundStyle(color); Text(value.networkRate).font(.system(.title2, design: .rounded, weight: .semibold)).monospacedDigit() }
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
    }
}

private struct MiniRate: View {
    let label: String; let value: Double; let color: Color
    var body: some View { HStack(spacing: 4) { Text(label).foregroundStyle(color); Text(value.networkRate).monospacedDigit() }.font(.callout).frame(width: 126, alignment: .trailing) }
}
