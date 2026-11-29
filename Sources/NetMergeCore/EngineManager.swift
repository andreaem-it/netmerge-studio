import Foundation

public final class EngineManager: @unchecked Sendable {
    public static let managedRoot = URL(fileURLWithPath: "/Library/Application Support/NetMergeStudio/Engine", isDirectory: true)
    public static let managedBinary = managedRoot.appendingPathComponent("current/net-merge")
    public static let stateDirectory = URL(fileURLWithPath: "/var/run/net-merge", isDirectory: true)
    public static let engineStateDirectory = URL(fileURLWithPath: "/Library/Application Support/net-merge", isDirectory: true)

    private let fileManager: FileManager
    private let runner: ProcessRunning

    public init(fileManager: FileManager = .default, runner: ProcessRunning = ProcessRunner()) {
        self.fileManager = fileManager
        self.runner = runner
    }

    public func discoverInstallations() async -> [EngineInstallation] {
        let candidates: [(URL, EngineInstallation.Origin)] = [
            (Self.managedBinary, .managed),
            (URL(fileURLWithPath: "/opt/net-merge/bin/net-merge"), .system),
            (URL(fileURLWithPath: "/usr/local/bin/net-merge"), .system),
            (URL(fileURLWithPath: "/opt/homebrew/bin/net-merge"), .homebrew)
        ]
        var seen = Set<String>()
        var result: [EngineInstallation] = []
        for (url, origin) in candidates where fileManager.fileExists(atPath: url.path) {
            let resolved = url.resolvingSymlinksInPath()
            guard seen.insert(resolved.path).inserted else { continue }
            let executable = fileManager.isExecutableFile(atPath: resolved.path)
            let version = executable ? await version(at: resolved) : nil
            result.append(EngineInstallation(path: resolved, version: version, origin: origin, isExecutable: executable))
        }
        return result
    }

    public func preferredInstallation() async -> EngineInstallation? {
        let installations = await discoverInstallations()
        return installations.first(where: { $0.origin == .managed && $0.isExecutable })
            ?? installations.first(where: { $0.isExecutable })
    }

    public func managedInstallation() async -> EngineInstallation? {
        await discoverInstallations().first(where: { $0.origin == .managed && $0.isExecutable })
    }

    public func version(at binary: URL) async -> String? {
        guard let result = try? await runner.run(binary, arguments: ["version"], environment: nil), result.status == 0 else { return nil }
        return result.output.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "net-merge ", with: "")
    }

    public func readStatus(now: Date = Date()) throws -> EngineStatus {
        let url = Self.stateDirectory.appendingPathComponent("status.json")
        let data = try Data(contentsOf: url, options: .uncached)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let status = try decoder.decode(EngineStatus.self, from: data)
        guard now.timeIntervalSince(status.updated) <= 3.5 else { throw NetMergeError.staleStatus }
        return status
    }
}
