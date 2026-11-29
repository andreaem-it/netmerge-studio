import CryptoKit
import Foundation

public actor EngineUpdater {
    public static let releasesURL = URL(string: "https://api.github.com/repos/net-merge/net-merge/releases/latest")!
    public static let macAssetName = "net-merge-macos-universal.tar.gz"

    private let session: URLSession
    private let fileManager: FileManager
    private let runner: ProcessRunning
    private let helper: PrivilegedHelping

    public init(
        session: URLSession = .shared,
        fileManager: FileManager = .default,
        runner: ProcessRunning = ProcessRunner(),
        helper: PrivilegedHelping = PrivilegedHelperClient()
    ) {
        self.session = session
        self.fileManager = fileManager
        self.runner = runner
        self.helper = helper
    }

    public func latestRelease() async throws -> (release: GitHubRelease, asset: GitHubRelease.Asset, digest: String) {
        var request = URLRequest(url: Self.releasesURL)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("NetMergeStudio/1", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw NetMergeError.invalidRelease("GitHub API non disponibile") }
        let release = try JSONDecoder().decode(GitHubRelease.self, from: data)
        guard let asset = release.assets.first(where: { $0.name == Self.macAssetName }) else {
            throw NetMergeError.invalidRelease("asset macOS universal assente")
        }
        guard let digest = asset.digest?.removingPrefix("sha256:"), digest.count == 64 else {
            throw NetMergeError.invalidRelease("digest SHA-256 assente")
        }
        return (release, asset, digest.lowercased())
    }

    public func downloadAndInstall() async throws -> String {
        let latest = try await latestRelease()
        let stagingRoot = try stagingDirectory()
        let archive = stagingRoot.appendingPathComponent(latest.asset.name)
        let (temporary, response) = try await session.download(from: latest.asset.browserDownloadURL)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw NetMergeError.invalidRelease("download fallito") }
        try fileManager.moveItem(at: temporary, to: archive)
        let actual = try Self.sha256(of: archive)
        guard actual == latest.digest else { throw NetMergeError.checksumMismatch(expected: latest.digest, actual: actual) }

        let extracted = stagingRoot.appendingPathComponent("extracted", isDirectory: true)
        try fileManager.createDirectory(at: extracted, withIntermediateDirectories: true)
        let tar = try await runner.run(URL(fileURLWithPath: "/usr/bin/tar"), arguments: ["-xzf", archive.path, "-C", extracted.path], environment: nil)
        guard tar.status == 0 else { throw NetMergeError.commandFailed(tar.error) }
        let binary = extracted.appendingPathComponent("net-merge")
        guard fileManager.isExecutableFile(atPath: binary.path) else { throw NetMergeError.invalidRelease("binario non eseguibile nell’archivio") }
        let probe = try await runner.run(binary, arguments: ["version"], environment: nil)
        guard probe.status == 0 else { throw NetMergeError.commandFailed(probe.error) }

        try await helper.perform(.installEngine(source: binary, version: latest.release.tagName))
        return latest.release.tagName
    }

    private func stagingDirectory() throws -> URL {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("NetMergeStudio/Staging", isDirectory: true)
        try fileManager.createDirectory(at: base, withIntermediateDirectories: true)
        let directory = base.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    public static func sha256(of url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while true {
            let chunk = try handle.read(upToCount: 1_048_576) ?? Data()
            if chunk.isEmpty { break }
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}

private extension String {
    func removingPrefix(_ prefix: String) -> String {
        hasPrefix(prefix) ? String(dropFirst(prefix.count)) : self
    }
}
