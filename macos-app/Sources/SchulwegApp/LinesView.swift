import SwiftUI
import Charts
import SchulwegCore

/// Pünktlichkeit je Linie und Einstiegshalt.
struct LinesView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        let lines = Stats.byLine(model.trips)
        VStack(alignment: .leading, spacing: 12) {
            Table(lines) {
                TableColumn("Richtung") { l in Text(l.dir.label) }.width(70)
                TableColumn("Linie") { l in Text(l.line).bold() }.width(60)
                TableColumn("Ab Haltestelle") { l in Text(l.from) }.width(min: 140, ideal: 200)
                TableColumn("Fahrten") { l in Text("\(l.count)").monospacedDigit() }.width(55)
                TableColumn("Ausfälle") { l in Text("\(l.cancelled)").foregroundStyle(l.cancelled > 0 ? .orange : .primary) }.width(60)
                TableColumn("Ø Abfahrt") { l in Text(F.minutes(l.meanDepartureDelay)).monospacedDigit() }.width(75)
                TableColumn("Ø Ankunft") { l in Text(F.minutes(l.meanArrivalDelay)).monospacedDigit() }.width(75)
                TableColumn("90 %-Wert") { l in Text(F.minutes(l.p90ArrivalDelay)).monospacedDigit() }.width(75)
                TableColumn("Max.") { l in Text(F.minutes(l.maxDelay)).monospacedDigit() }.width(60)
            }
            .frame(minHeight: 180)
            Card(title: "Ø Ankunftsverspätung je Linie") {
                Chart(lines.filter { $0.meanArrivalDelay != nil }) { l in
                    BarMark(x: .value("Ø min", l.meanArrivalDelay ?? 0), y: .value("Linie", "\(l.line) ab \(l.from)"))
                        .foregroundStyle(by: .value("Richtung", l.dir.label))
                }
                .chartForegroundStyleScale(directionColors)
                .frame(height: CGFloat(max(120, 28 * lines.count)))
            }
        }
        .padding(16)
    }
}
