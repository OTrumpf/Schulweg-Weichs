import SwiftUI
import SchulwegCore

enum F {
    static func pct(_ v: Double?) -> String {
        guard let v else { return "–" }
        return String(format: "%.0f %%", v * 100)
    }
    static func minutes(_ v: Double?, signed: Bool = true) -> String {
        guard let v else { return "–" }
        let s = String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",")
        return (signed && v > 0 ? "+" : "") + s + " min"
    }
    static func minutes(_ v: Int?, signed: Bool = true) -> String {
        guard let v else { return "–" }
        return (signed && v > 0 ? "+" : "") + "\(v) min"
    }
    static func num(_ v: Int?) -> String { v.map(String.init) ?? "–" }
}

/// Farbe für eine Verspätung in Minuten.
func delayColor(_ d: Int?, threshold: Int) -> Color {
    guard let d else { return .secondary }
    if d <= 0 { return .green }
    if d <= threshold { return .primary }
    if d <= 10 { return .orange }
    return .red
}

func statusColor(_ s: TransferStatus) -> Color {
    switch s {
    case .ok: return .green
    case .knapp: return .orange
    case .verpasst: return .red
    case .unbekannt: return .secondary
    }
}

func rateColor(_ r: Double?, good: Double = 0.9, ok: Double = 0.75) -> Color {
    guard let r else { return .secondary }
    return r >= good ? .green : (r >= ok ? .orange : .red)
}

struct KPI: View {
    let title: String
    let value: String
    var detail: String? = nil
    var color: Color = .primary
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.system(size: 26, weight: .semibold, design: .rounded)).foregroundStyle(color)
                .lineLimit(1).minimumScaleFactor(0.6)
            if let detail { Text(detail).font(.caption2).foregroundStyle(.secondary).lineLimit(2) }
        }
        .frame(maxWidth: .infinity, minHeight: 78, alignment: .topLeading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: .controlBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.15)))
    }
}

struct Card<Content: View>: View {
    let title: String
    var subtitle: String? = nil
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                if let subtitle { Text(subtitle).font(.caption).foregroundStyle(.secondary) }
            }
            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .controlBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.secondary.opacity(0.15)))
    }
}

struct StatusBadge: View {
    let status: TransferStatus
    var body: some View {
        Text(status.label)
            .font(.caption.bold())
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(Capsule().fill(statusColor(status).opacity(0.18)))
            .foregroundStyle(statusColor(status))
    }
}

struct DelayText: View {
    let delay: Int?
    let threshold: Int
    var body: some View {
        Text(F.minutes(delay)).monospacedDigit().foregroundStyle(delayColor(delay, threshold: threshold))
    }
}

let directionColors: KeyValuePairs<String, Color> = ["Hinfahrt": .blue, "Rückfahrt": .purple]
