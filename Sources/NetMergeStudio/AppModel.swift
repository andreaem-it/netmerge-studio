import AppKit
import Combine
import Foundation
import NetMergeCore

@MainActor
final class AppModel: ObservableObject {
    @Published var interfaces: [NetworkInterface] = []
    @Published var engineState: EngineRuntimeState = .unavailable
    @Published var installations: [EngineInstallation] = []
    @Published var configuration = EngineConfiguration()
    @Published var linkQualities: [String: LinkQuality] = [:]
    @Published var profiles: [ConfigurationProfile] = []
    @Published var activeProfileID: UUID?
    @Published var notificationsEnabled = false
    @Published var isWorking = false
    @Published var activityMessage = "Pronto"
    @Published var lastError: String?
    @Published var selectedSection: AppSection? = .dashboard

    let networkMonitor = NetworkMonitor()
    let qualityMonitor = NetworkQualityMonitor()
    let engineManager = EngineManager()
    let engineController = EngineController()
    let engineUpdater = EngineUpdater()
    private let notificationService = NotificationService()
    private let profileStore = ProfileStore()
    private var monitoringTask: Task<Void, Never>?
    private var qualityTask: Task<Void, Never>?
    private var didRefresh = false
    private var intentionalStopPending = false

    init() {
        loadConfiguration()
        profiles = profileStore.load()
        notificationsEnabled = UserDefaults.standard.bool(forKey: "notificationsEnabled")
        monitoringTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                try? await Task.sleep(for: .seconds(1))
            }
        }
        qualityTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            while !Task.isCancelled {
                guard let self else { return }
                let names = self.activeInterfaces.map(\.name)
                self.linkQualities = await self.qualityMonitor.probe(interfaces: names)
                try? await Task.sleep(for: .seconds(15))
            }
        }
    }

    deinit { monitoringTask?.cancel(); qualityTask?.cancel() }

    var activeInterfaces: [NetworkInterface] { interfaces.filter(\.isUp) }
    var totalDownload: Double { activeInterfaces.reduce(0) { $0 + $1.downloadBytesPerSecond } }
    var totalUpload: Double { activeInterfaces.reduce(0) { $0 + $1.uploadBytesPerSecond } }
    var activeCount: Int { activeInterfaces.count }
    var hasManagedEngine: Bool { installations.contains { $0.origin == .managed && $0.isExecutable } }
    var activeProfile: ConfigurationProfile? { profiles.first { $0.id == activeProfileID } }

    var isRunning: Bool {
        if case .running = engineState { return true }
        return false
    }

    func refresh() async {
        let previousActive = Set(activeInterfaces.map(\.name))
        let previouslyRunning = isRunning
        interfaces = networkMonitor.snapshot()
        engineState = await engineController.status()
        if installations.isEmpty { installations = await engineManager.discoverInstallations() }
        if didRefresh { reportOperationalChanges(previousActive: previousActive, previouslyRunning: previouslyRunning) }
        didRefresh = true
    }

    func start() {
        guard !isWorking else { return }
        isWorking = true
        engineState = .starting
        activityMessage = "Avvio del motore…"
        Task {
            do {
                try saveConfiguration()
                let log = try logURL()
                try await engineController.start(configuration: configuration, logFile: log)
                try? await Task.sleep(for: .seconds(1.2))
                await refresh()
                activityMessage = "Motore avviato"
            } catch { lastError = error.localizedDescription; engineState = .failed(error.localizedDescription) }
            isWorking = false
        }
    }

    func stop() {
        guard !isWorking else { return }
        isWorking = true
        intentionalStopPending = true
        activityMessage = "Arresto del motore…"
        Task {
            do { try await engineController.stop(); activityMessage = "Motore arrestato" }
            catch { lastError = error.localizedDescription }
            try? await Task.sleep(for: .milliseconds(600))
            await refresh()
            isWorking = false
        }
    }

    func installLatest() {
        guard !isWorking else { return }
        isWorking = true
        activityMessage = "Download e verifica SHA-256…"
        Task {
            do {
                let version = try await engineUpdater.downloadAndInstall()
                activityMessage = "Motore \(version) installato"
                installations = await engineManager.discoverInstallations()
            } catch { lastError = error.localizedDescription; activityMessage = "Aggiornamento non riuscito" }
            isWorking = false
        }
    }

    func toggleInterface(_ name: String, included: Bool) {
        if included {
            configuration.includedInterfaces.insert(name)
        } else {
            if configuration.includedInterfaces.isEmpty {
                configuration.includedInterfaces = Set(interfaces.map(\.name))
            }
            configuration.includedInterfaces.remove(name)
        }
        try? saveConfiguration()
    }

    func applyLimit(name: String, value: Double) {
        configuration.limitsMbps[name] = value
        try? saveConfiguration()
        guard isRunning else { return }
        Task {
            do { try await engineController.setLimit(interface: name, megabitsPerSecond: value) }
            catch { lastError = error.localizedDescription }
        }
    }

    func quality(for interfaceName: String) -> LinkQuality? { linkQualities[interfaceName] }

    func setNotificationsEnabled(_ enabled: Bool) {
        if !enabled {
            notificationsEnabled = false
            UserDefaults.standard.set(false, forKey: "notificationsEnabled")
            return
        }
        Task {
            let granted = await notificationService.requestAuthorization()
            notificationsEnabled = granted
            UserDefaults.standard.set(granted, forKey: "notificationsEnabled")
            if !granted { lastError = "Le notifiche non sono state autorizzate nelle Impostazioni di Sistema." }
        }
    }

    func createProfile(named rawName: String) {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        guard !profiles.contains(where: { $0.name.compare(name, options: .caseInsensitive) == .orderedSame }) else {
            lastError = "Esiste già un profilo chiamato \(name)."
            return
        }
        let profile = ConfigurationProfile(name: name, configuration: configuration)
        profiles.append(profile)
        profiles.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        activeProfileID = profile.id
        persistProfiles()
        activityMessage = "Profilo \(name) creato"
    }

    func applyProfile(_ id: UUID) {
        guard let profile = profiles.first(where: { $0.id == id }) else { return }
        activeProfileID = id
        configuration = profile.configuration
        try? saveConfiguration()
        activityMessage = isRunning ? "Profilo applicato; riavvia il motore" : "Profilo \(profile.name) applicato"
    }

    func updateActiveProfile() {
        guard let id = activeProfileID, let index = profiles.firstIndex(where: { $0.id == id }) else { return }
        profiles[index].configuration = configuration
        profiles[index].modifiedAt = Date()
        persistProfiles()
        activityMessage = "Profilo \(profiles[index].name) aggiornato"
    }

    func deleteActiveProfile() {
        guard let id = activeProfileID, let profile = profiles.first(where: { $0.id == id }) else { return }
        profiles.removeAll { $0.id == id }
        activeProfileID = nil
        persistProfiles()
        activityMessage = "Profilo \(profile.name) eliminato"
    }

    func revealLogs() {
        if let url = try? logURL() { NSWorkspace.shared.activateFileViewerSelecting([url]) }
    }

    private func configurationURL() throws -> URL {
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("NetMergeStudio", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent("configuration.json")
    }

    private func logURL() throws -> URL {
        let directory = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Logs/NetMergeStudio", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent("engine.log")
    }

    private func saveConfiguration() throws {
        let data = try JSONEncoder().encode(configuration)
        try data.write(to: configurationURL(), options: .atomic)
    }

    private func loadConfiguration() {
        guard let url = try? configurationURL(), let data = try? Data(contentsOf: url),
              let value = try? JSONDecoder().decode(EngineConfiguration.self, from: data) else { return }
        configuration = value
    }

    private func persistProfiles() {
        do { try profileStore.save(profiles) }
        catch { lastError = "Impossibile salvare i profili: \(error.localizedDescription)" }
    }

    private func reportOperationalChanges(previousActive: Set<String>, previouslyRunning: Bool) {
        guard notificationsEnabled else {
            intentionalStopPending = false
            return
        }
        let currentActive = Set(activeInterfaces.map(\.name))
        let labels = Dictionary(uniqueKeysWithValues: interfaces.map { ($0.name, $0.displayName) })
        for name in currentActive.subtracting(previousActive) {
            let displayName = labels[name] ?? name
            Task { await notificationService.send(title: "Link disponibile", body: "\(displayName) può essere usato dall’aggregazione.") }
        }
        for name in previousActive.subtracting(currentActive) {
            let displayName = labels[name] ?? name
            Task { await notificationService.send(title: "Link disconnesso", body: "\(displayName) non dispone più di una route Internet.") }
        }
        if previouslyRunning, !isRunning, !intentionalStopPending {
            Task { await notificationService.send(title: "Motore Net-merge fermo", body: "L’aggregazione si è interrotta in modo inatteso.") }
        }
        intentionalStopPending = false
    }
}

enum AppSection: String, CaseIterable, Identifiable {
    case dashboard, connections, engine, diagnostics
    var id: Self { self }
    var title: String {
        switch self {
        case .dashboard: "Panoramica"
        case .connections: "Connessioni"
        case .engine: "Motore"
        case .diagnostics: "Diagnostica"
        }
    }
    var symbol: String {
        switch self {
        case .dashboard: "waveform.path.ecg"
        case .connections: "point.3.connected.trianglepath.dotted"
        case .engine: "gearshape.2"
        case .diagnostics: "stethoscope"
        }
    }
}
