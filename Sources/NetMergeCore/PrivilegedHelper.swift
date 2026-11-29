import Foundation

public enum PrivilegedOperation: Equatable, Sendable {
    case installEngine(source: URL, version: String)
    case restoreBackup
    case startEngine(binary: URL, configuration: EngineConfiguration, logFile: URL)
    case cleanup(binary: URL)

    public var arguments: [String] {
        switch self {
        case .installEngine(let source, let version): return ["install-engine", source.path, version]
        case .restoreBackup: return ["restore-backup"]
        case .startEngine(let binary, let config, let logFile):
            var args = ["start-engine", binary.path, logFile.path, config.ipv6Mode]
            args.append(config.phoneCooling ? "1" : "0")
            args.append(String(config.phoneCoolMbps))
            args.append(config.includedInterfaces.sorted().joined(separator: ","))
            for (name, weight) in config.weights.sorted(by: { $0.key < $1.key }) { args += ["--weight", "\(name)=\(weight)"] }
            for (name, limit) in config.limitsMbps.sorted(by: { $0.key < $1.key }) { args += ["--limit", "\(name)=\(limit)"] }
            return args
        case .cleanup(let binary): return ["cleanup", binary.path]
        }
    }
}

public protocol PrivilegedHelping: Sendable {
    func perform(_ operation: PrivilegedOperation) async throws
}

public struct PrivilegedHelperClient: PrivilegedHelping {
    private let runner: ProcessRunning
    private let helperURL: URL?

    public init(runner: ProcessRunning = ProcessRunner(), helperURL: URL? = nil) {
        self.runner = runner
        self.helperURL = helperURL
    }

    public func perform(_ operation: PrivilegedOperation) async throws {
        guard let helper = resolvedHelperURL else { throw NetMergeError.commandFailed("helper privilegiato non trovato nel bundle") }
        let command = ([helper.path] + operation.arguments).map(Self.shellQuote).joined(separator: " ")
        let script = "do shell script \"\(Self.appleScriptEscape(command))\" with administrator privileges"
        let result = try await runner.run(URL(fileURLWithPath: "/usr/bin/osascript"), arguments: ["-e", script], environment: nil)
        guard result.status == 0 else { throw NetMergeError.commandFailed(result.error.trimmingCharacters(in: .whitespacesAndNewlines)) }
    }

    private var resolvedHelperURL: URL? {
        if let helperURL { return helperURL }
        if let bundled = Bundle.main.executableURL?.deletingLastPathComponent().appendingPathComponent("NetMergePrivilegedHelper"),
           FileManager.default.isExecutableFile(atPath: bundled.path) { return bundled }
        let development = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent(".build/debug/NetMergePrivilegedHelper")
        return FileManager.default.isExecutableFile(atPath: development.path) ? development : nil
    }

    public static func shellQuote(_ value: String) -> String { "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'" }
    private static func appleScriptEscape(_ value: String) -> String { value.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") }
}
