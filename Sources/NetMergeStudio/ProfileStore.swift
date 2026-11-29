import Foundation
import NetMergeCore

struct ProfileStore {
    private let fileManager = FileManager.default

    func load() -> [ConfigurationProfile] {
        guard let data = try? Data(contentsOf: url()),
              let profiles = try? JSONDecoder().decode([ConfigurationProfile].self, from: data) else { return [] }
        return profiles.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func save(_ profiles: [ConfigurationProfile]) throws {
        let data = try JSONEncoder().encode(profiles)
        try data.write(to: url(), options: .atomic)
    }

    private func url() throws -> URL {
        let directory = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("NetMergeStudio", isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent("profiles.json")
    }
}
