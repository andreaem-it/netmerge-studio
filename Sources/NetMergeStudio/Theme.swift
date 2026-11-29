import NetMergeCore
import SwiftUI

enum StudioTheme {
    static let inbound = Color(red: 0.18, green: 0.82, blue: 0.78)
    static let outbound = Color(red: 1.0, green: 0.38, blue: 0.28)
    static let healthy = Color(red: 0.38, green: 0.82, blue: 0.45)
    static let warning = Color(red: 1.0, green: 0.72, blue: 0.24)
    static let panel = Color(nsColor: .controlBackgroundColor)
}

struct SectionSurface<Content: View>: View {
    let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        content
            .padding(18)
            .background(StudioTheme.panel.opacity(0.74), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(.separator.opacity(0.45)))
    }
}

struct StatusDot: View {
    let color: Color
    var body: some View {
        Circle().fill(color).frame(width: 8, height: 8).accessibilityHidden(true)
    }
}

struct QualityReadout: View {
    let quality: LinkQuality?
    var compact = false

    private var label: String {
        guard let quality else { return "Misurazione…" }
        switch quality.level {
        case .excellent: return "Eccellente"
        case .good: return "Buona"
        case .degraded: return "Instabile"
        case .unavailable: return "Non raggiungibile"
        }
    }

    private var color: Color {
        guard let quality else { return .secondary }
        switch quality.level {
        case .excellent: return StudioTheme.healthy
        case .good: return StudioTheme.healthy.opacity(0.72)
        case .degraded: return StudioTheme.warning
        case .unavailable: return .secondary
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            StatusDot(color: color)
            Text(label).fontWeight(.medium)
            if !compact, let quality, let latency = quality.latencyMilliseconds {
                Text("\(latency.formatted(.number.precision(.fractionLength(0)))) ms")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
        .font(.caption)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        guard let quality else { return "Qualità in misurazione" }
        let latency = quality.latencyMilliseconds.map { "latenza \($0.formatted(.number.precision(.fractionLength(0)))) millisecondi" } ?? "latenza non disponibile"
        return "Qualità \(label), \(latency), perdita \(quality.packetLossPercent.formatted(.number.precision(.fractionLength(0)))) percento"
    }
}
