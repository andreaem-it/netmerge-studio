import Darwin
import Foundation

public final class NetworkMonitor: @unchecked Sendable {
    private struct Counters { let received: UInt64; let sent: UInt64; let isUp: Bool }
    private var previous: [String: (Counters, Date)] = [:]
    private var histories: [String: [TrafficPoint]] = [:]
    private var portNames: [String: String] = [:]
    private var routedInterfaces = Set<String>()
    private var routesUpdatedAt = Date.distantPast
    private let lock = NSLock()

    public init() { portNames = Self.loadPortNames() }

    public func snapshot(at date: Date = Date()) -> [NetworkInterface] {
        lock.lock(); defer { lock.unlock() }
        var pointer: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&pointer) == 0, let first = pointer else { return [] }
        defer { freeifaddrs(pointer) }
        var values: [String: Counters] = [:]
        var cursor: UnsafeMutablePointer<ifaddrs>? = first
        while let item = cursor {
            let info = item.pointee
            if let dataPointer = info.ifa_data, let address = info.ifa_addr, Int32(address.pointee.sa_family) == AF_LINK {
                let name = String(cString: info.ifa_name)
                guard name.range(of: #"^(en|feth)\d+$"#, options: .regularExpression) != nil else { cursor = info.ifa_next; continue }
                let data = dataPointer.assumingMemoryBound(to: if_data.self).pointee
                values[name] = Counters(
                    received: UInt64(data.ifi_ibytes),
                    sent: UInt64(data.ifi_obytes),
                    isUp: (Int32(info.ifa_flags) & IFF_UP) != 0 && (Int32(info.ifa_flags) & IFF_RUNNING) != 0
                )
            }
            cursor = info.ifa_next
        }
        let activeRoutes = activeRouteInterfaces(at: date)

        let interfaces = values.map { name, counters -> NetworkInterface in
            let old = previous[name]
            let elapsed = max(date.timeIntervalSince(old?.1 ?? date), 0.001)
            let down = old.map { Double(counters.received >= $0.0.received ? counters.received - $0.0.received : 0) / elapsed } ?? 0
            let up = old.map { Double(counters.sent >= $0.0.sent ? counters.sent - $0.0.sent : 0) / elapsed } ?? 0
            var history = histories[name] ?? []
            history.append(TrafficPoint(date: date, downloadBytesPerSecond: down, uploadBytesPerSecond: up))
            history = Array(history.suffix(120))
            histories[name] = history
            let display = portNames[name] ?? name
            return NetworkInterface(
                name: name,
                displayName: display,
                kind: Self.kind(name: name, displayName: display),
                isUp: counters.isUp && activeRoutes.contains(name),
                downloadBytesPerSecond: down,
                uploadBytesPerSecond: up,
                totalReceivedBytes: counters.received,
                totalSentBytes: counters.sent,
                history: history
            )
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        previous = values.mapValues { ($0, date) }
        return interfaces
    }

    private func activeRouteInterfaces(at date: Date) -> Set<String> {
        guard date.timeIntervalSince(routesUpdatedAt) >= 3 else { return routedInterfaces }
        routesUpdatedAt = date
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/netstat")
        process.arguments = ["-rn"]
        process.standardOutput = output
        guard (try? process.run()) != nil else { return routedInterfaces }
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return routedInterfaces }
        let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        routedInterfaces = Self.defaultRouteInterfaces(from: text)
        return routedInterfaces
    }

    static func defaultRouteInterfaces(from routingTable: String) -> Set<String> {
        Set(routingTable.split(separator: "\n").compactMap { line in
            let fields = line.split(whereSeparator: \.isWhitespace)
            guard fields.first == "default", let candidate = fields.last else { return nil }
            let name = String(candidate)
            guard name.range(of: #"^(en|feth)\d+$"#, options: .regularExpression) != nil else { return nil }
            return name
        })
    }

    private static func kind(name: String, displayName: String) -> InterfaceKind {
        let lower = displayName.lowercased()
        if name.hasPrefix("feth") || lower.contains("iphone") || lower.contains("mobile") || lower.contains("usb") { return .tethering }
        if lower.contains("wi-fi") || lower.contains("airport") { return .wifi }
        if lower.contains("ethernet") || lower.contains("thunderbolt") { return .ethernet }
        return .other
    }

    private static func loadPortNames() -> [String: String] {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/networksetup")
        process.arguments = ["-listallhardwareports"]
        process.standardOutput = output
        guard (try? process.run()) != nil else { return [:] }
        process.waitUntilExit()
        let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        var names: [String: String] = [:]
        var port: String?
        for line in text.split(separator: "\n").map(String.init) {
            if line.hasPrefix("Hardware Port: ") { port = String(line.dropFirst("Hardware Port: ".count)) }
            if line.hasPrefix("Device: "), let port { names[String(line.dropFirst("Device: ".count))] = port }
        }
        return names
    }
}
