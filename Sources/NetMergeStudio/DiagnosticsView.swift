import NetMergeCore
import SwiftUI

struct DiagnosticsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Diagnostica").font(.system(size: 28, weight: .semibold, design: .rounded))
                    Text("Stato operativo letto dal file ufficiale `/var/run/net-merge/status.json`; nessun dato è simulato.").foregroundStyle(.secondary)
                }
                SectionSurface {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack { Text("Stato motore").font(.headline); Spacer(); Text(model.activityMessage).foregroundStyle(.secondary) }
                        switch model.engineState {
                        case .running(let status):
                            Grid(alignment: .leading, horizontalSpacing: 28, verticalSpacing: 10) {
                                GridRow { Text("PID").foregroundStyle(.secondary); Text(String(status.pid)).monospacedDigit() }
                                GridRow { Text("Modalità").foregroundStyle(.secondary); Text(localizedMode(status.mode)) }
                                GridRow { Text("IPv6").foregroundStyle(.secondary); Text(localizedIPv6(status.v6)).fixedSize(horizontal: false, vertical: true) }
                                GridRow { Text("Avviato").foregroundStyle(.secondary); Text(status.since.formatted(date: .abbreviated, time: .standard)) }
                            }
                            Divider()
                            ForEach(status.nics, id: \.name) { nic in
                                HStack { Text(nic.name).fontWeight(.medium); Text(nic.state).foregroundStyle(nic.state == "up" ? StudioTheme.healthy : StudioTheme.warning); Spacer(); Text("\(nic.active) flussi attivi").monospacedDigit(); Text("↓ \(nic.rateIn.networkRate)").foregroundStyle(StudioTheme.inbound); Text("↑ \(nic.rateOut.networkRate)").foregroundStyle(StudioTheme.outbound) }
                                    .font(.callout)
                            }
                        case .failed(let error): Label(error, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red)
                        case .starting: ProgressView("Avvio…")
                        case .stopped: ContentUnavailableView("Motore fermo", systemImage: "stop.circle")
                        case .unavailable: ContentUnavailableView("Stato non disponibile", systemImage: "questionmark.circle")
                        }
                    }
                }
                SectionSurface {
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle("Notifiche operative", isOn: Binding(
                            get: { model.notificationsEnabled },
                            set: { model.setNotificationsEnabled($0) }
                        ))
                        Text("Avvisa quando un link ottiene o perde una route Internet e quando il motore si arresta in modo inatteso.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                HStack { Button("Mostra log nel Finder") { model.revealLogs() }; Button("Copia rapporto") { copyReport() }; Spacer() }
            }.padding(26)
        }.navigationTitle("Diagnostica")
    }

    private func copyReport() {
        let report = """
        NetMerge Studio diagnostics
        Date: \(Date().formatted(.iso8601))
        Interfaces: \(model.interfaces.map { "\($0.name):\($0.isUp ? "up" : "down")" }.joined(separator: ", "))
        Installations: \(model.installations.map { $0.path.path }.joined(separator: ", "))
        Engine running: \(model.isRunning)
        Quality: \(model.linkQualities.values.sorted { $0.interfaceName < $1.interfaceName }.map { "\($0.interfaceName): latency=\($0.latencyMilliseconds?.description ?? "n/a")ms jitter=\($0.jitterMilliseconds?.description ?? "n/a")ms loss=\($0.packetLossPercent)%" }.joined(separator: ", "))
        """
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(report, forType: .string)
    }

    private func localizedMode(_ value: String) -> String {
        value.contains("system-wide") ? "Sistema intero" : value
    }

    private func localizedIPv6(_ value: String) -> String {
        if value.contains("refused") { return "Automatico · fallback IPv4 attivo perché non tutti i link dispongono di IPv6" }
        if value.lowercased().contains("off") { return "Disattivato" }
        if value.lowercased().contains("on") { return "Attivo" }
        return value
    }
}
