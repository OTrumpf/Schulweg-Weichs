import SwiftUI
import Charts
import SchulwegCore

/// Ausgefallene Fahrten.
struct CancellationsView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        let trips = model.trips
        let cancelled = trips.filter(\.cancelled).sorted { $0.plannedDeparture > $1.plannedDeparture }
        let byWeekday = Stats.byWeekday(trips, settings: model.settings)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 10) {
                    KPI(title: "Ausgefallene Fahrten", value: "\(cancelled.count)",
                        detail: "von \(trips.count) beobachteten", color: cancelled.isEmpty ? .green : .orange)
                    KPI(title: "Ausfallquote", value: F.pct(trips.isEmpty ? nil : Double(cancelled.count) / Double(trips.count)))
                    KPI(title: "Betroffene Tage", value: "\(Set(cancelled.map { TimeFmt.isoDay($0.serviceDay) }).count)")
                }
                Card(title: "Ausfälle nach Wochentag") {
                    Chart(byWeekday) { g in
                        BarMark(x: .value("Tag", g.label), y: .value("Ausfälle", g.summary.cancelled))
                            .foregroundStyle(by: .value("Richtung", g.dir?.label ?? ""))
                            .position(by: .value("Richtung", g.dir?.label ?? ""))
                    }
                    .chartForegroundStyleScale(directionColors)
                    .chartXScale(domain: Array(TimeFmt.weekdayNames.prefix(5)))
                    .frame(height: 180)
                }
                Card(title: "Liste der Ausfälle") {
                    if cancelled.isEmpty {
                        Text("Keine Ausfälle im gewählten Zeitraum.").foregroundStyle(.green)
                    } else {
                        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 5) {
                            GridRow {
                                Text("Tag"); Text("Richtung"); Text("Verbindung"); Text("Ausgefallen")
                            }.font(.caption.bold()).foregroundStyle(.secondary)
                            ForEach(cancelled) { t in
                                GridRow {
                                    Text(TimeFmt.day(t.serviceDay)).monospacedDigit()
                                    Text(t.dir.label)
                                    Text(t.patternKey).monospacedDigit()
                                    Text(t.legs.filter(\.cancelled).map { "\($0.line) ab \($0.from) \(TimeFmt.hm($0.plannedDeparture))" }
                                        .joined(separator: ", "))
                                }
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
    }
}
