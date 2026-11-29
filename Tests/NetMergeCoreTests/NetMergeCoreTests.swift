import XCTest
@testable import NetMergeCore

final class NetMergeCoreTests: XCTestCase {
    func testOfficialStatusSchemaDecodes() throws {
        let json = #"{"PID":42,"Mode":"system-wide","V6":"auto","Since":"2026-11-28T10:00:00Z","Updated":"2026-11-28T10:00:01Z","NICs":[{"Name":"en0","IP":"192.0.2.2","IP6":"","State":"up","State6":"-","Weight":1,"Weight6":1,"Present":true,"Active":2,"Total":8,"Failed":0,"BytesIn":100,"BytesOut":40,"RateIn":20,"RateOut":10,"LinkIn":25,"LinkOut":12,"Peak":30,"Peak6":0,"LimitMbps":0,"Phone":false,"CoolMbps":0}]}"#
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let status = try decoder.decode(EngineStatus.self, from: Data(json.utf8))
        XCTAssertEqual(status.pid, 42)
        XCTAssertEqual(status.nics.first?.name, "en0")
        XCTAssertEqual(status.nics.first?.rateIn, 20)
    }

    func testSHA256UsesKnownVector() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try Data("net-merge".utf8).write(to: url)
        XCTAssertEqual(try EngineUpdater.sha256(of: url), "0b6a3c11cb2730d13b10c579b8a58693896c1b12ece2e944b4d52f53347839f5")
    }

    func testPrivilegedArgumentsAreStructured() {
        var config = EngineConfiguration()
        config.includedInterfaces = ["en0", "en7"]
        config.weights = ["en7": 2.5]
        config.limitsMbps = ["en0": 50]
        let arguments = PrivilegedOperation.startEngine(
            binary: URL(fileURLWithPath: "/opt/net-merge/bin/net-merge"),
            configuration: config,
            logFile: URL(fileURLWithPath: "/Users/test/Library/Logs/NetMergeStudio/engine.log")
        ).arguments
        XCTAssertEqual(arguments.first, "start-engine")
        XCTAssertTrue(arguments.contains("en0,en7"))
        XCTAssertTrue(arguments.contains("en7=2.5"))
        XCTAssertTrue(arguments.contains("en0=50.0"))
    }

    func testLatestReleasePayloadSelectsOfficialMacAsset() throws {
        let data = Data(#"{"tag_name":"v1.2.3","assets":[{"name":"net-merge-macos-universal.tar.gz","digest":"sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa","browser_download_url":"https://example.test/net-merge.tar.gz"}]}"#.utf8)
        let release = try JSONDecoder().decode(GitHubRelease.self, from: data)
        XCTAssertEqual(release.tagName, "v1.2.3")
        XCTAssertEqual(release.assets.first?.name, EngineUpdater.macAssetName)
    }

    func testNetworkMonitorReturnsOnlySupportedHardwareNames() {
        let interfaces = NetworkMonitor().snapshot()
        for interface in interfaces {
            XCTAssertNotNil(interface.name.range(of: #"^(en|feth)\d+$"#, options: .regularExpression))
            XCTAssertGreaterThanOrEqual(interface.downloadBytesPerSecond, 0)
            XCTAssertGreaterThanOrEqual(interface.uploadBytesPerSecond, 0)
        }
    }

    func testDefaultRouteParserExcludesLinkLocalOnlyAndVirtualInterfaces() {
        let table = """
        Destination Gateway Flags Netif Expire
        default 172.20.10.1 UGScg en8
        default 192.168.2.1 UGScIg en0
        169.254 link#30 UCSI en13 !
        default link#27 UScg utun8
        """
        XCTAssertEqual(NetworkMonitor.defaultRouteInterfaces(from: table), ["en0", "en8"])
    }

    func testQualityParserUsesRealPingSummary() {
        let output = """
        4 packets transmitted, 4 packets received, 0.0% packet loss
        round-trip min/avg/max/stddev = 18.200/24.500/31.100/4.700 ms
        """
        let quality = NetworkQualityMonitor.parse(output: output, interfaceName: "en0")
        XCTAssertEqual(quality.latencyMilliseconds, 24.5)
        XCTAssertEqual(quality.jitterMilliseconds, 4.7)
        XCTAssertEqual(quality.packetLossPercent, 0)
        XCTAssertEqual(quality.level, .excellent)
    }

    func testQualityParserPreservesUnavailableMeasurement() {
        let quality = NetworkQualityMonitor.parse(
            output: "4 packets transmitted, 0 packets received, 100.0% packet loss",
            interfaceName: "en8"
        )
        XCTAssertNil(quality.latencyMilliseconds)
        XCTAssertEqual(quality.packetLossPercent, 100)
        XCTAssertEqual(quality.level, .unavailable)
    }

    func testConfigurationProfileRoundTrip() throws {
        var configuration = EngineConfiguration()
        configuration.includedInterfaces = ["en0", "en8"]
        configuration.weights = ["en8": 2]
        let profile = ConfigurationProfile(name: "Wi-Fi + iPhone", configuration: configuration)
        let decoded = try JSONDecoder().decode(ConfigurationProfile.self, from: JSONEncoder().encode(profile))
        XCTAssertEqual(decoded, profile)
    }
}
