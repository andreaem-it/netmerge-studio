import Foundation

public actor EngineController {
    private let manager: EngineManager
    private let runner: ProcessRunning
    private let helper: PrivilegedHelping

    public init(manager: EngineManager = EngineManager(), runner: ProcessRunning = ProcessRunner(), helper: PrivilegedHelping = PrivilegedHelperClient()) {
        self.manager = manager
        self.runner = runner
        self.helper = helper
    }

    public func status() -> EngineRuntimeState {
        do { return .running(try manager.readStatus()) }
        catch NetMergeError.staleStatus { return .stopped }
        catch CocoaError.fileReadNoSuchFile { return .stopped }
        catch { return .failed(error.localizedDescription) }
    }

    public func start(configuration: EngineConfiguration, logFile: URL) async throws {
        guard let installation = await manager.managedInstallation() else { throw NetMergeError.commandFailed("installa prima una copia gestita e verificata del motore") }
        try await helper.perform(.startEngine(binary: installation.path, configuration: configuration, logFile: logFile))
    }

    public func stop() async throws {
        guard let installation = await manager.preferredInstallation() else { throw NetMergeError.engineNotFound }
        let result = try await runner.run(installation.path, arguments: ["off"], environment: nil)
        guard result.status == 0 else { throw NetMergeError.commandFailed(result.error) }
    }

    public func setLimit(interface name: String, megabitsPerSecond: Double) async throws {
        guard let installation = await manager.preferredInstallation() else { throw NetMergeError.engineNotFound }
        let result = try await runner.run(installation.path, arguments: ["limit", name, String(megabitsPerSecond)], environment: nil)
        guard result.status == 0 else { throw NetMergeError.commandFailed(result.error) }
    }

    public func cleanup() async throws {
        guard let installation = await manager.preferredInstallation() else { throw NetMergeError.engineNotFound }
        try await helper.perform(.cleanup(binary: installation.path))
    }
}
