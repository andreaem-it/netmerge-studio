import Foundation

public struct NetworkQualityMonitor: Sendable {
    private let runner: any ProcessRunning
    private let target: String

    public init(runner: any ProcessRunning = ProcessRunner(), target: String = "1.1.1.1") {
        self.runner = runner
        self.target = target
    }

    public func probe(interface name: String) async -> LinkQuality {
        do {
            let result = try await runner.run(
                URL(fileURLWithPath: "/sbin/ping"),
                arguments: ["-n", "-q", "-c", "4", "-W", "1000", "-b", name, target],
                environment: ["LC_ALL": "C"]
            )
            return Self.parse(output: result.output + "\n" + result.error, interfaceName: name)
        } catch {
            return LinkQuality(interfaceName: name, latencyMilliseconds: nil, jitterMilliseconds: nil, packetLossPercent: 100)
        }
    }

    public func probe(interfaces: [String]) async -> [String: LinkQuality] {
        await withTaskGroup(of: LinkQuality.self) { group in
            for name in interfaces {
                group.addTask { await probe(interface: name) }
            }
            var values: [String: LinkQuality] = [:]
            for await quality in group { values[quality.interfaceName] = quality }
            return values
        }
    }

    static func parse(output: String, interfaceName: String, measuredAt: Date = Date()) -> LinkQuality {
        let loss = capture(#"([0-9.]+)% packet loss"#, in: output).flatMap(Double.init) ?? 100
        let summary = captures(#"(?:round-trip|rtt) min/avg/max/(?:stddev|mdev) = ([0-9.]+)/([0-9.]+)/([0-9.]+)/([0-9.]+) ms"#, in: output)
        return LinkQuality(
            interfaceName: interfaceName,
            latencyMilliseconds: summary.count == 4 ? Double(summary[1]) : nil,
            jitterMilliseconds: summary.count == 4 ? Double(summary[3]) : nil,
            packetLossPercent: loss,
            measuredAt: measuredAt
        )
    }

    private static func capture(_ pattern: String, in text: String) -> String? {
        captures(pattern, in: text).first
    }

    private static func captures(_ pattern: String, in text: String) -> [String] {
        guard let expression = try? NSRegularExpression(pattern: pattern),
              let match = expression.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return [] }
        return (1..<match.numberOfRanges).compactMap { index in
            guard let range = Range(match.range(at: index), in: text) else { return nil }
            return String(text[range])
        }
    }
}
