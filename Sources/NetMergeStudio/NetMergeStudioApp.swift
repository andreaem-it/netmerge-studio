import SwiftUI

@main
struct NetMergeStudioApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            ContentView().environmentObject(model).preferredColorScheme(nil)
        }
        .defaultSize(width: 1120, height: 720)
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Aggiorna stato") { Task { await model.refresh() } }.keyboardShortcut("r")
            }
        }

        MenuBarExtra("NetMerge Studio", systemImage: model.isRunning ? "point.3.connected.trianglepath.dotted" : "point.3.filled.connected.trianglepath.dotted") {
            VStack(alignment: .leading) {
                Text(model.isRunning ? "Aggregazione attiva" : "Motore fermo").font(.headline)
                Text("↓ \(model.totalDownload.networkRate)   ↑ \(model.totalUpload.networkRate)").monospacedDigit()
                if !model.profiles.isEmpty {
                    Picker("Profilo", selection: Binding(
                        get: { model.activeProfileID },
                        set: { value in
                            if let value { model.applyProfile(value) }
                            else { model.activeProfileID = nil }
                        }
                    )) {
                        Text("Nessuno").tag(UUID?.none)
                        ForEach(model.profiles) { profile in Text(profile.name).tag(Optional(profile.id)) }
                    }
                }
                Divider()
                Button(model.isRunning ? "Arresta" : "Avvia") { model.isRunning ? model.stop() : model.start() }
                Button("Aggiorna stato") { Task { await model.refresh() } }
                Divider()
                Button("Esci") { NSApplication.shared.terminate(nil) }
            }.padding(8).frame(width: 250)
        }
        .menuBarExtraStyle(.window)
    }
}
