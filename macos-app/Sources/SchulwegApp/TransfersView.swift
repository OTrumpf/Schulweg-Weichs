import SwiftUI
import Charts
import SchulwegCore

/// Umstiegszeiten und verpasste Anschlüsse.
struct TransfersView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        let trips = model.trips
        let points = Stats.transferPoints(trips)
        let transfers = trips.flatMap(\.transfers).filter { $0.realBuffer != nil }
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if points.isEmpty {
                    Text("In den gefilterten Fahrten gibt es keine Umstiege.").foregroundStyle(.secondary)
                } else {
                    Card(title: "Umstiegspunkte",
                         subtitle: "Puffer = Zeit zwischen Ankunft und Abfahrt des Anschlusses minus Fußweg. Knapp < \(model.settings.tightBuffer) min, verpasst < \(model.settings.missedBelow) min.") {
                        TransferPointTable(points: points).frame(minHeight: CGFloat(60 + 26 * min(points.count, 8)))
                    }
                    Card(title: "Verteilung des tatsächlichen Umstiegspuffers", subtitle: "Je Umstiegspunkt, in Minuten") {
                        Chart(transfers) { t in
                            BarMark(x: .value("Puffer (min)", max(-10, min(t.realBuffer ?? 0, 20))),
                                    y: .value("Anzahl", 1))
                                .foregroundStyle(by: .value("Umstieg", t.pointKey))
                        }
                        .chartXAxisLabel("Minuten (≤ −10 und ≥ 20 zusammengefasst)")
                        .frame(height: 220)
                    }
                    Card(title: "Zubringer-Verspätung vs. Puffer",
                         subtitle: "Jeder Punkt ist ein Umstieg. Unterhalb der Linie ist der Anschluss weg.") {
                        Chart {
                            RuleMark(y: .value("Grenze", model.settings.missedBelow))
                                .foregroundStyle(.red.opacity(0.6))
                                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                            ForEach(transfers.filter { $0.feederDelay != nil }) { t in
                                PointMark(x: .value("Verspätung Zubringer", t.feederDelay ?? 0),
                                          y: .value("Puffer", t.realBuffer ?? 0))
                                    .foregroundStyle(statusColor(t.status))
                            }
                        }
                        .chartXAxisLabel("Verspätung des Zubringers (min)")
                        .chartYAxisLabel("Puffer (min)")
                        .frame(height: 240)
                    }
                    Card(title: "Verpasste und knappe Anschlüsse") {
                        TransferList(transfers: transfers.filter { $0.status != .ok }
                            .sorted { ($0.serviceDay, $0.plannedFeederArrival ?? .distantPast) > ($1.serviceDay, $1.plannedFeederArrival ?? .distantPast) })
                    }
                }
            }
            .padding(20)
        }
    }
}

struct TransferPointTable: View {
    let points: [TransferPointStat]
    var body: some View {
        Table(points) {
            TableColumn("Richtung") { p in Text(p.dir.label) }.width(70)
            TableColumn("Umstieg") { p in Text(p.key) }.width(min: 160, ideal: 240)
            TableColumn("Anzahl") { p in Text("\(p.count)").monospacedDigit() }.width(50)
            TableColumn("Fußweg") { p in Text("\(p.walk) min").monospacedDigit() }.width(55)
            TableColumn("Puffer Soll") { p in Text(F.minutes(p.plannedBuffer, signed: false)).monospacedDigit() }.width(75)
            TableColumn("Ø Puffer Ist") { p in Text(F.minutes(p.meanBuffer, signed: false)).monospacedDigit() }.width(80)
            TableColumn("Min. Puffer") { p in
                Text(F.minutes(p.minBuffer, signed: false)).monospacedDigit()
                    .foregroundStyle((p.minBuffer ?? 0) < 0 ? .red : .primary)
            }.width(75)
            TableColumn("Ø Zubringer") { p in Text(F.minutes(p.meanFeederDelay)).monospacedDigit() }.width(80)
            TableColumn("Knapp") { p in Text(F.pct(p.tightRate)).foregroundStyle(p.tight > 0 ? .orange : .primary) }.width(55)
            TableColumn("Verpasst") { p in
                Text("\(F.pct(p.missedRate)) (\(p.missed))").foregroundStyle(p.missed > 0 ? .red : .green)
            }.width(80)
        }
    }
}

struct TransferList: View {
    let transfers: [TransferResult]
    var body: some View {
        if transfers.isEmpty {
            Text("Keine – alle Anschlüsse wurden erreicht.").foregroundStyle(.green)
        } else {
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 5) {
                GridRow {
                    Text("Tag"); Text("Richtung"); Text("Umstieg"); Text("Ankunft Soll"); Text("Zubringer")
                    Text("Anschluss"); Text("Puffer Soll → Ist"); Text("Status")
                }.font(.caption.bold()).foregroundStyle(.secondary)
                ForEach(transfers.prefix(200)) { t in
                    GridRow {
                        Text(TimeFmt.day(t.serviceDay)).monospacedDigit()
                        Text(t.dir.label)
                        Text(t.pointKey)
                        Text(t.plannedFeederArrival.map(TimeFmt.hm) ?? "–").monospacedDigit()
                        Text(F.minutes(t.feederDelay)).monospacedDigit()
                        Text(F.minutes(t.connectingDelay)).monospacedDigit()
                        Text("\(F.minutes(t.plannedBuffer, signed: false)) → \(F.minutes(t.realBuffer, signed: false))").monospacedDigit()
                        StatusBadge(status: t.status)
                    }
                }
            }
        }
    }
}
