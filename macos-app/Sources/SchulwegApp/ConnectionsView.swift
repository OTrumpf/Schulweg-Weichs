import SwiftUI
import Charts
import SchulwegCore

/// Auswertung je wiederkehrender Verbindung (gleiche Abfahrtszeit + Linien an verschiedenen Tagen).
struct ConnectionsView: View {
    @EnvironmentObject var model: AppModel
    @State private var selection: GroupStat.ID?

    var body: some View {
        let trips = model.trips
        let stats = Stats.byPattern(trips, settings: model.settings)
        VSplitView {
            Table(stats, selection: $selection) {
                TableColumn("Richtung") { g in Text(g.dir?.label ?? "") }.width(70)
                TableColumn("Verbindung") { g in Text(g.label).monospacedDigit() }.width(min: 160, ideal: 220)
                TableColumn("Fahrten") { g in Text("\(g.summary.trips)").monospacedDigit() }.width(55)
                TableColumn("Pünktlich") { g in
                    Text(F.pct(g.summary.punctuality)).foregroundStyle(rateColor(g.summary.punctuality))
                }.width(70)
                TableColumn("Ø Verspätung") { g in Text(F.minutes(g.summary.meanDelay)).monospacedDigit() }.width(90)
                TableColumn("90 %-Wert") { g in Text(F.minutes(g.summary.p90Delay)).monospacedDigit() }.width(80)
                TableColumn("Max.") { g in Text(F.minutes(g.summary.maxDelay)).monospacedDigit() }.width(60)
                TableColumn("Ausfälle") { g in Text("\(g.summary.cancelled)").monospacedDigit() }.width(60)
                TableColumn("Anschluss verpasst") { g in
                    Text(g.summary.transfers == 0 ? "–" : "\(g.summary.transfersMissed) / \(g.summary.transfers)")
                        .foregroundStyle(g.summary.transfersMissed > 0 ? .red : .primary)
                }.width(110)
                TableColumn("Umstieg knapp") { g in
                    Text(g.summary.transfers == 0 ? "–" : "\(g.summary.transfersTight)")
                }.width(90)
            }
            .frame(minHeight: 200)

            Group {
                if let sel = selection, let g = stats.first(where: { $0.id == sel }) {
                    PatternDetail(stat: g, trips: trips.filter { $0.dir == g.dir && $0.patternKey == g.key })
                } else {
                    Text("Verbindung auswählen, um den Verlauf über die Tage zu sehen.")
                        .foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(minHeight: 260)
        }
    }
}

struct PatternDetail: View {
    @EnvironmentObject var model: AppModel
    let stat: GroupStat
    let trips: [Trip]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("\(stat.dir?.longLabel ?? "") · \(stat.label)").font(.title3.bold())
                if let t = trips.first {
                    Text(t.legs.map { "\($0.line) \($0.from) \(TimeFmt.hm($0.plannedDeparture)) → \($0.to)\($0.plannedArrival.map { " " + TimeFmt.hm($0) } ?? "")" }
                        .joined(separator: "   ·   "))
                        .font(.callout).foregroundStyle(.secondary)
                }
                Card(title: "Verspätung am Ziel je Tag", subtitle: "Rot = Anschluss verpasst, grau = Ausfall") {
                    Chart(trips) { t in
                        BarMark(x: .value("Tag", t.serviceDay, unit: .day),
                                y: .value("Verspätung", t.cancelled ? 0 : (t.passengerDelay ?? 0)))
                            .foregroundStyle(t.cancelled ? Color.gray : (t.missedTransfer ? Color.red : Color.blue))
                    }
                    .chartYAxisLabel("min")
                    .frame(height: 180)
                }
                if !(trips.first?.transfers.isEmpty ?? true) {
                    Card(title: "Umstiege dieser Verbindung") {
                        TransferPointTable(points: Stats.transferPoints(trips))
                            .frame(minHeight: 90)
                    }
                }
            }
            .padding(16)
        }
    }
}
