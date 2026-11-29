import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        NavigationSplitView {
            List(AppSection.allCases, selection: $model.selectedSection) { section in
                Label(section.title, systemImage: section.symbol).tag(section)
            }
            .navigationTitle("NetMerge Studio")
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: 8) {
                    StatusDot(color: model.isRunning ? StudioTheme.healthy : .secondary)
                    Text(model.isRunning ? "Aggregazione attiva" : "Motore fermo")
                    Spacer()
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(12)
            }
        } detail: {
            Group {
                switch model.selectedSection ?? .dashboard {
                case .dashboard: DashboardView()
                case .connections: ConnectionsView()
                case .engine: EngineView()
                case .diagnostics: DiagnosticsView()
                }
            }
            .frame(minWidth: 760, minHeight: 560)
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .toolbar {
            ToolbarItemGroup {
                Button { Task { await model.refresh() } } label: { Label("Aggiorna", systemImage: "arrow.clockwise") }
                    .disabled(model.isWorking)
                Button(model.isRunning ? "Arresta" : "Avvia", systemImage: model.isRunning ? "stop.fill" : "play.fill") {
                    model.isRunning ? model.stop() : model.start()
                }
                .buttonStyle(.borderedProminent)
                .tint(model.isRunning ? StudioTheme.outbound : StudioTheme.inbound)
                .disabled(model.isWorking || !model.hasManagedEngine)
            }
        }
        .alert("NetMerge Studio", isPresented: Binding(
            get: { model.lastError != nil },
            set: { if !$0 { model.lastError = nil } }
        )) { Button("OK") { model.lastError = nil } } message: { Text(model.lastError ?? "Errore sconosciuto") }
    }
}
