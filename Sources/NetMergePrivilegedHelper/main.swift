import Darwin
import Foundation
import NetMergeCore

enum Helper {
    static let fileManager = FileManager.default
    static let root = EngineManager.managedRoot
    static let current = EngineManager.managedBinary
    static let backup = root.appendingPathComponent("previous", isDirectory: true)

    static func requireRoot() throws {
        guard geteuid() == 0 else { throw NetMergeError.invalidHelperRequest("il helper deve essere eseguito come root") }
    }

    static func validateInstalledEngine(_ url: URL) throws {
        let path = url.standardizedFileURL.path
        guard path == current.path else {
            throw NetMergeError.invalidHelperRequest("percorso del motore non autorizzato")
        }
        guard fileManager.isExecutableFile(atPath: path) else { throw NetMergeError.invalidHelperRequest("binario non eseguibile") }
    }

    static func validateStagedSource(_ url: URL) throws {
        let path = url.standardizedFileURL.path
        let expression = #"^/Users/[^/]+/Library/Application Support/NetMergeStudio/Staging/[0-9A-Fa-f-]+/extracted/net-merge$"#
        guard path.range(of: expression, options: .regularExpression) != nil else {
            throw NetMergeError.invalidHelperRequest("sorgente di staging non autorizzata")
        }
        var info = stat()
        guard lstat(path, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG else {
            throw NetMergeError.invalidHelperRequest("la sorgente deve essere un file regolare, non un link")
        }
    }

    static func copyStagedFile(_ source: URL, to destination: URL) throws {
        let descriptor = open(source.path, O_RDONLY | O_NOFOLLOW)
        guard descriptor >= 0 else { throw NetMergeError.invalidHelperRequest("impossibile aprire lo staging in sicurezza") }
        let input = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        fileManager.createFile(atPath: destination.path, contents: nil, attributes: [.posixPermissions: 0o755])
        let output = try FileHandle(forWritingTo: destination)
        defer { try? output.close() }
        while true {
            let data = try input.read(upToCount: 1_048_576) ?? Data()
            if data.isEmpty { break }
            try output.write(contentsOf: data)
        }
    }

    static func install(source: URL, version: String) throws {
        try validateStagedSource(source)
        try fileManager.createDirectory(at: root, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o755])
        let currentDirectory = current.deletingLastPathComponent()
        let candidate = root.appendingPathComponent("candidate-\(UUID().uuidString)", isDirectory: true)
        try fileManager.createDirectory(at: candidate, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o755])
        let candidateBinary = candidate.appendingPathComponent("net-merge")
        try copyStagedFile(source, to: candidateBinary)
        try fileManager.setAttributes([.posixPermissions: 0o755, .ownerAccountID: 0, .groupOwnerAccountID: 0], ofItemAtPath: candidateBinary.path)

        let probe = Process()
        let pipe = Pipe()
        probe.executableURL = candidateBinary
        probe.arguments = ["version"]
        probe.standardOutput = pipe
        probe.standardError = pipe
        try probe.run(); probe.waitUntilExit()
        guard probe.terminationStatus == 0 else { try? fileManager.removeItem(at: candidate); throw NetMergeError.commandFailed("il nuovo binario non supera il controllo version") }
        try Data(version.utf8).write(to: candidate.appendingPathComponent("VERSION"), options: .atomic)

        if fileManager.fileExists(atPath: backup.path) { try fileManager.removeItem(at: backup) }
        if fileManager.fileExists(atPath: currentDirectory.path) { try fileManager.moveItem(at: currentDirectory, to: backup) }
        do { try fileManager.moveItem(at: candidate, to: currentDirectory) }
        catch {
            if fileManager.fileExists(atPath: backup.path) { try? fileManager.moveItem(at: backup, to: currentDirectory) }
            throw error
        }
    }

    static func restore() throws {
        let currentDirectory = current.deletingLastPathComponent()
        guard fileManager.fileExists(atPath: backup.path) else { throw NetMergeError.invalidHelperRequest("nessun backup disponibile") }
        let failed = root.appendingPathComponent("failed-\(UUID().uuidString)")
        if fileManager.fileExists(atPath: currentDirectory.path) { try fileManager.moveItem(at: currentDirectory, to: failed) }
        do { try fileManager.moveItem(at: backup, to: currentDirectory); try? fileManager.removeItem(at: failed) }
        catch { if fileManager.fileExists(atPath: failed.path) { try? fileManager.moveItem(at: failed, to: currentDirectory) }; throw error }
    }

    static func start(arguments: ArraySlice<String>) throws {
        guard arguments.count >= 6 else { throw NetMergeError.invalidHelperRequest("argomenti start-engine incompleti") }
        let values = Array(arguments)
        let binary = URL(fileURLWithPath: values[0])
        try validateInstalledEngine(binary)
        let log = URL(fileURLWithPath: values[1]).standardizedFileURL
        guard log.path.hasPrefix("/Users/") && log.path.contains("/Library/Logs/NetMergeStudio/") else { throw NetMergeError.invalidHelperRequest("percorso log non autorizzato") }
        try fileManager.createDirectory(at: log.deletingLastPathComponent(), withIntermediateDirectories: true)
        fileManager.createFile(atPath: log.path, contents: nil)
        let handle = try FileHandle(forWritingTo: log)

        var engineArguments = ["run", "-hidden", "-stats", "0", "-log", log.path, "-ipv6", values[2], "-phone-cooling=\(values[3] == "1")", "-phone-cool", values[4]]
        if !values[5].isEmpty { engineArguments += ["-include", values[5]] }
        var index = 6
        while index < values.count {
            guard index + 1 < values.count else { throw NetMergeError.invalidHelperRequest("opzione incompleta") }
            if values[index] == "--weight" {
                engineArguments += ["-weight", values[index + 1]]
            } else if values[index] == "--limit" {
                guard let separator = values[index + 1].lastIndex(of: "=") else { throw NetMergeError.invalidHelperRequest("limite non valido") }
                let name = String(values[index + 1][..<separator])
                let value = String(values[index + 1][values[index + 1].index(after: separator)...])
                guard !name.isEmpty, Double(value) != nil else { throw NetMergeError.invalidHelperRequest("limite non valido") }
                let limitProcess = Process()
                limitProcess.executableURL = binary
                limitProcess.arguments = ["limit", name, value]
                limitProcess.standardOutput = handle
                limitProcess.standardError = handle
                try limitProcess.run(); limitProcess.waitUntilExit()
                guard limitProcess.terminationStatus == 0 else { throw NetMergeError.commandFailed("impossibile applicare il limite a \(name)") }
            } else {
                throw NetMergeError.invalidHelperRequest("opzione di avvio non consentita")
            }
            index += 2
        }
        let process = Process()
        process.executableURL = binary
        process.arguments = engineArguments
        process.standardOutput = handle
        process.standardError = handle
        try process.run()
    }

    static func cleanup(binary: URL) throws {
        try validateInstalledEngine(binary)
        let process = Process(); process.executableURL = binary; process.arguments = ["cleanup"]
        try process.run(); process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw NetMergeError.commandFailed("cleanup ha restituito \(process.terminationStatus)") }
    }
}

do {
    try Helper.requireRoot()
    let args = Array(CommandLine.arguments.dropFirst())
    guard let command = args.first else { throw NetMergeError.invalidHelperRequest("operazione mancante") }
    switch command {
    case "install-engine" where args.count == 3:
        try Helper.install(source: URL(fileURLWithPath: args[1]), version: args[2])
    case "restore-backup" where args.count == 1:
        try Helper.restore()
    case "start-engine":
        try Helper.start(arguments: args.dropFirst())
    case "cleanup" where args.count == 2:
        try Helper.cleanup(binary: URL(fileURLWithPath: args[1]))
    default:
        throw NetMergeError.invalidHelperRequest("operazione non consentita")
    }
} catch {
    FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
    exit(1)
}
