import NetMergeCore
import SwiftUI

struct EngineView: View {
    @EnvironmentObject private var model: AppModel
    @State private var newProfileName = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Motore Net-merge").font(.system(size: 28, weight: .semibold, design: .rounded))
                    Text("La GUI e il motore hanno cicli di aggiornamento indipendenti. L’archivio ufficiale viene verificato prima di ogni installazione.").foregroundStyle(.secondary)
                }
                installationPanel
                profilePanel
                runtimePanel
            }.padding(26)
        }.navigationTitle("Motore")
    }

    private var profilePanel: some View {
        SectionSurface {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Profilo operativo").font(.headline)
                        Text("Salva link, pesi, limiti e opzioni del motore.").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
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
                        .labelsHidden()
                        .frame(width: 220)
                    }
                }
                Divider()
                HStack(spacing: 10) {
                    TextField("Nome del nuovo profilo", text: $newProfileName)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit { createProfile() }
                    Button("Crea profilo") { createProfile() }
                        .disabled(newProfileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    if model.activeProfile != nil {
                        Button("Aggiorna") { model.updateActiveProfile() }
                        Button("Elimina", role: .destructive) { model.deleteActiveProfile() }
                    }
                }
                if let profile = model.activeProfile {
                    Text("“\(profile.name)” è stato modificato il \(profile.modifiedAt.formatted(date: .abbreviated, time: .shortened)).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func createProfile() {
        model.createProfile(named: newProfileName)
        if model.lastError == nil { newProfileName = "" }
    }

    private var installationPanel: some View {
        SectionSurface {
            VStack(alignment: .leading, spacing: 14) {
                HStack { Text("Installazioni rilevate").font(.headline); Spacer(); Button("Scarica ultima versione") { model.installLatest() }.disabled(model.isWorking) }
                if model.installations.isEmpty {
                    ContentUnavailableView("Net-merge non installato", systemImage: "shippingbox", description: Text("Non è necessario Homebrew."))
                } else {
                    ForEach(model.installations) { install in
                        HStack {
                            Image(systemName: install.origin == .managed ? "checkmark.seal.fill" : "magnifyingglass").foregroundStyle(install.origin == .managed ? StudioTheme.healthy : .secondary)
                            VStack(alignment: .leading) { Text(install.version ?? "Versione sconosciuta").fontWeight(.medium); Text(install.path.path).font(.caption.monospaced()).foregroundStyle(.secondary).textSelection(.enabled) }
                            Spacer(); Text(install.origin.rawValue.capitalized).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                if model.isWorking { ProgressView(model.activityMessage).controlSize(.small) }
            }
        }
    }

    private var runtimePanel: some View {
        SectionSurface {
            VStack(alignment: .leading, spacing: 14) {
                HStack { Text("Esecuzione headless").font(.headline); Spacer(); StatusDot(color: model.isRunning ? StudioTheme.healthy : .secondary); Text(model.isRunning ? "Attiva" : "Ferma") }
                Picker("IPv6", selection: $model.configuration.ipv6Mode) { Text("Automatico").tag("auto"); Text("Sempre attivo").tag("on"); Text("Disattivato").tag("off") }.frame(maxWidth: 330)
                Toggle("Raffreddamento hotspot telefonico", isOn: $model.configuration.phoneCooling)
                HStack { Button(model.isRunning ? "Arresta motore" : "Avvia motore") { model.isRunning ? model.stop() : model.start() }.buttonStyle(.borderedProminent).tint(model.isRunning ? StudioTheme.outbound : StudioTheme.inbound).disabled(model.isWorking || !model.hasManagedEngine); Text("Le modifiche a selezione e pesi richiedono un riavvio.").font(.caption).foregroundStyle(.secondary) }
            }
        }
    }
}
