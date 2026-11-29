import Foundation

public struct ProcessResult: Sendable {
    public let output: String
    public let error: String
    public let status: Int32
}

public protocol ProcessRunning: Sendable {
    func run(_ executable: URL, arguments: [String], environment: [String: String]?) async throws -> ProcessResult
}

public struct ProcessRunner: ProcessRunning {
    public init() {}

    public func run(_ executable: URL, arguments: [String], environment: [String: String]? = nil) async throws -> ProcessResult {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            let stdout = Pipe()
            let stderr = Pipe()
            process.executableURL = executable
            process.arguments = arguments
            process.standardOutput = stdout
            process.standardError = stderr
            if let environment { process.environment = environment }
            process.terminationHandler = { process in
                let out = stdout.fileHandleForReading.readDataToEndOfFile()
                let err = stderr.fileHandleForReading.readDataToEndOfFile()
                continuation.resume(returning: ProcessResult(
                    output: String(decoding: out, as: UTF8.self),
                    error: String(decoding: err, as: UTF8.self),
                    status: process.terminationStatus
                ))
            }
            do { try process.run() } catch { continuation.resume(throwing: error) }
        }
    }
}
