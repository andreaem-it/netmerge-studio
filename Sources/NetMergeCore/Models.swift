import Foundation

public enum InterfaceKind: String, Codable, CaseIterable, Sendable {
    case wifi, ethernet, tethering, other

    public var label: String {
        switch self {
        case .wifi: "Wi-Fi"
        case .ethernet: "Ethernet"
        case .tethering: "Tethering USB"
        case .other: "Altra"
        }
    }
}

public struct TrafficPoint: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let date: Date
    public let downloadBytesPerSecond: Double
    public let uploadBytesPerSecond: Double

    public init(id: UUID = UUID(), date: Date, downloadBytesPerSecond: Double, uploadBytesPerSecond: Double) {
        self.id = id
        self.date = date
        self.downloadBytesPerSecond = downloadBytesPerSecond
        self.uploadBytesPerSecond = uploadBytesPerSecond
    }
}

public struct NetworkInterface: Identifiable, Hashable, Sendable {
    public var id: String { name }
    public let name: String
    public let displayName: String
    public let kind: InterfaceKind
    public let isUp: Bool
    public let downloadBytesPerSecond: Double
    public let uploadBytesPerSecond: Double
    public let totalReceivedBytes: UInt64
    public let totalSentBytes: UInt64
    public var history: [TrafficPoint]

    public init(
        name: String,
        displayName: String,
        kind: InterfaceKind,
        isUp: Bool,
        downloadBytesPerSecond: Double,
        uploadBytesPerSecond: Double,
        totalReceivedBytes: UInt64,
        totalSentBytes: UInt64,
        history: [TrafficPoint] = []
    ) {
        self.name = name
        self.displayName = displayName
        self.kind = kind
        self.isUp = isUp
        self.downloadBytesPerSecond = downloadBytesPerSecond
        self.uploadBytesPerSecond = uploadBytesPerSecond
        self.totalReceivedBytes = totalReceivedBytes
        self.totalSentBytes = totalSentBytes
        self.history = history
    }
}

public struct EngineNICStatus: Codable, Hashable, Sendable {
    public let name: String
    public let ip: String
    public let ip6: String
    public let state: String
    public let state6: String
    public let weight: Double
    public let weight6: Double
    public let present: Bool
    public let active: Int64
    public let total: Int64
    public let failed: Int64
    public let bytesIn: Int64
    public let bytesOut: Int64
    public let rateIn: Double
    public let rateOut: Double
    public let linkIn: Double
    public let linkOut: Double
    public let peak: Double
    public let peak6: Double
    public let limitMbps: Double
    public let phone: Bool
    public let coolMbps: Double

    enum CodingKeys: String, CodingKey {
        case name = "Name", ip = "IP", ip6 = "IP6", state = "State", state6 = "State6"
        case weight = "Weight", weight6 = "Weight6", present = "Present", active = "Active"
        case total = "Total", failed = "Failed", bytesIn = "BytesIn", bytesOut = "BytesOut"
        case rateIn = "RateIn", rateOut = "RateOut", linkIn = "LinkIn", linkOut = "LinkOut"
        case peak = "Peak", peak6 = "Peak6", limitMbps = "LimitMbps", phone = "Phone", coolMbps = "CoolMbps"
    }
}

public struct EngineStatus: Codable, Hashable, Sendable {
    public let pid: Int32
    public let mode: String
    public let v6: String
    public let since: Date
    public let updated: Date
    public let nics: [EngineNICStatus]

    enum CodingKeys: String, CodingKey {
        case pid = "PID", mode = "Mode", v6 = "V6", since = "Since", updated = "Updated", nics = "NICs"
    }
}

public enum EngineRuntimeState: Equatable, Sendable {
    case unavailable
    case stopped
    case starting
    case running(EngineStatus)
    case failed(String)
}

public struct EngineInstallation: Identifiable, Hashable, Sendable {
    public enum Origin: String, Sendable { case managed, homebrew, system, custom }
    public var id: String { path.path }
    public let path: URL
    public let version: String?
    public let origin: Origin
    public let isExecutable: Bool

    public init(path: URL, version: String?, origin: Origin, isExecutable: Bool) {
        self.path = path
        self.version = version
        self.origin = origin
        self.isExecutable = isExecutable
    }
}

public struct EngineConfiguration: Codable, Equatable, Sendable {
    public var includedInterfaces: Set<String> = []
    public var weights: [String: Double] = [:]
    public var limitsMbps: [String: Double] = [:]
    public var ipv6Mode = "auto"
    public var phoneCooling = false
    public var phoneCoolMbps = 20.0

    public init() {}
}

public enum LinkQualityLevel: String, Codable, Sendable {
    case excellent, good, degraded, unavailable
}

public struct LinkQuality: Codable, Equatable, Sendable {
    public let interfaceName: String
    public let latencyMilliseconds: Double?
    public let jitterMilliseconds: Double?
    public let packetLossPercent: Double
    public let measuredAt: Date

    public init(
        interfaceName: String,
        latencyMilliseconds: Double?,
        jitterMilliseconds: Double?,
        packetLossPercent: Double,
        measuredAt: Date = Date()
    ) {
        self.interfaceName = interfaceName
        self.latencyMilliseconds = latencyMilliseconds
        self.jitterMilliseconds = jitterMilliseconds
        self.packetLossPercent = packetLossPercent
        self.measuredAt = measuredAt
    }

    public var level: LinkQualityLevel {
        guard let latencyMilliseconds, let jitterMilliseconds, packetLossPercent < 100 else { return .unavailable }
        if packetLossPercent == 0, latencyMilliseconds < 50, jitterMilliseconds < 10 { return .excellent }
        if packetLossPercent <= 2, latencyMilliseconds < 120, jitterMilliseconds < 30 { return .good }
        return .degraded
    }
}

public struct ConfigurationProfile: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var configuration: EngineConfiguration
    public var modifiedAt: Date

    public init(id: UUID = UUID(), name: String, configuration: EngineConfiguration, modifiedAt: Date = Date()) {
        self.id = id
        self.name = name
        self.configuration = configuration
        self.modifiedAt = modifiedAt
    }
}

public struct GitHubRelease: Decodable, Sendable {
    public struct Asset: Decodable, Sendable {
        public let name: String
        public let digest: String?
        public let browserDownloadURL: URL
        enum CodingKeys: String, CodingKey {
            case name, digest
            case browserDownloadURL = "browser_download_url"
        }
    }
    public let tagName: String
    public let assets: [Asset]
    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name", assets
    }
}

public enum NetMergeError: LocalizedError, Equatable {
    case engineNotFound
    case invalidRelease(String)
    case checksumMismatch(expected: String, actual: String)
    case commandFailed(String)
    case staleStatus
    case invalidHelperRequest(String)

    public var errorDescription: String? {
        switch self {
        case .engineNotFound: "Binario Net-merge non trovato."
        case .invalidRelease(let message): "Release non valida: \(message)"
        case .checksumMismatch(let expected, let actual): "Verifica SHA-256 fallita (atteso \(expected), ottenuto \(actual))."
        case .commandFailed(let message): "Comando Net-merge fallito: \(message)"
        case .staleStatus: "Lo stato del motore non è aggiornato."
        case .invalidHelperRequest(let message): "Richiesta privilegiata rifiutata: \(message)"
        }
    }
}

public extension Double {
    var networkRate: String {
        let bits = self * 8
        if bits >= 1_000_000_000 { return String(format: "%.1f Gbit/s", bits / 1_000_000_000) }
        if bits >= 1_000_000 { return String(format: "%.1f Mbit/s", bits / 1_000_000) }
        if bits >= 1_000 { return String(format: "%.0f Kbit/s", bits / 1_000) }
        return String(format: "%.0f bit/s", bits)
    }
}
