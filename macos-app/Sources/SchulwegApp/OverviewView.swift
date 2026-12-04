import SwiftUI
import Charts
import SchulwegCore

struct OverviewView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        let trips = model.trips
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(directions, id: \.self) { dir in
                    DirectionSummary(dir: dir, summary: model.summary(for: dir), threshold: model.settings.punctualThreshold,
                                     deadline: model.settings.schoolArrivalDeadline)
                }
                Card(title: "Verteilung der Ankunftsverspätung",
                     subtitle: "Minuten am Ziel aus Fahrgastsicht (verpasster Anschluss = Ankunft mit dem nächsten erreichbaren Fahrzeug)") {
                    DelayHistogram(bins: Stats.histogram(trips)).frame(height: 220)
                }
                Card(title: "Verlauf je Schultag", subtitle: "Mittlere Verspätung am Ziel") {
                    DailyChart(days: Stats.daily(trips, settings: model.settings)).frame(height: 220)
                }
                Card(title: "Problematischste Verbindungen",
                     subtitle: "Wiederkehrende Verbindungen mit der niedrigsten Pünktlichkeit (mind. 3 Fahrten)") {
                    WorstPatterns(stats: Stats.byPattern(trips, settings: model.settings))
                }
            }
            .padding(20)
        }
    }

    private var directions: [Direction] {
        switch model.directionFilter {
        case .beide: return Direction.allCases
        case .hin: return [.hin]
        case .rueck: return [.rueck]
        }
    }
}

struct DirectionSummary: View {
    let dir: Direction
    let summary: Summary
    let threshold: Int
    let deadline: Int

    var body: some View {
        Card(title: dir.longLabel,
             subtitle: "\(summary.trips) Fahrten an \(summary.days) Tagen · pünktlich = höchstens \(threshold) min Verspätung") {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                KPI(title: "Pünktlichkeit", value: F.pct(summary.punctuality),
                    detail: "\(summary.punctual) von \(summary.measured) gemessenen Fahrten",
                    color: rateColor(summary.punctuality))
                KPI(title: "Ø Verspätung am Ziel", value: F.minutes(summary.meanDelay),
                    detail: "Median \(F.minutes(summary.medianDelay)) · 90 % ≤ \(F.minutes(summary.p90Delay))")
                KPI(title: "Größte Verspätung", value: F.minutes(summary.maxDelay),
                    color: delayColor(summary.maxDelay, threshold: threshold))
                KPI(title: "Ausfälle", value: F.pct(summary.cancelRate),
                    detail: "\(summary.cancelled) Fahrten ausgefallen",
                    color: summary.cancelled > 0 ? .orange : .green)
                KPI(title: "Anschluss verpasst", value: F.pct(summary.missedRate),
                    detail: "\(summary.transfersMissed) von \(summary.transfers) Umstiegen",
                    color: rateColor(summary.missedRate.map { 1 - $0 }, good: 0.97, ok: 0.9))
                KPI(title: "Umstieg knapp", value: F.pct(summary.tightRate),
                    detail: "\(summary.transfersTight) Umstiege mit wenig Puffer")
                KPI(title: "Ø Umstiegspuffer", value: F.minutes(summary.meanBuffer, signed: false),
                    detail: "nach Abzug des Fußwegs")
                if dir == .hin {
                    KPI(title: "Zu spät zur Schule", value: F.pct(summary.lateForSchoolRate),
                        detail: "\(summary.lateForSchool) von \(summary.plannedInTimeForSchool) planmäßig bis \(TimeFmt.hmString(minuteOfDay: deadline)) ankommenden Fahrten",
                        color: rateColor(summary.lateForSchoolRate.map { 1 - $0 }, good: 0.97, ok: 0.9))
                } else {
                    KPI(title: "Fahrten gemessen", value: "\(summary.measured)",
                        detail: "mit Echtzeitdaten am Ziel")
                }
            }
        }
    }
}

struct DelayHistogram: View {
    let bins: [DelayBin]
    var body: some View {
        if bins.isEmpty {
            Text("Keine Daten").foregroundStyle(.secondary)
        } else {
            Chart(bins) { b in
                BarMark(x: .value("Verspätung (min)", b.label), y: .value("Fahrten", b.count))
                    .foregroundStyle(by: .value("Richtung", b.dir.label))
                    .position(by: .value("Richtung", b.dir.label))
            }
            .chartForegroundStyleScale(directionColors)
            .chartXScale(domain: orderedLabels)
        }
    }
    private var orderedLabels: [String] {
        var seen = Set<String>()
        return bins.sorted { $0.order < $1.order }.map(\.label).filter { seen.insert($0).inserted }
    }
}

struct DailyChart: View {
    let days: [DailyStat]
    var body: some View {
        if days.isEmpty {
            Text("Keine Daten").foregroundStyle(.secondary)
        } else {
            Chart(days.filter { $0.summary.meanDelay != nil }) { d in
                LineMark(x: .value("Tag", d.day, unit: .day), y: .value("Ø Verspätung", d.summary.meanDelay ?? 0))
                    .foregroundStyle(by: .value("Richtung", d.dir.label))
                    .symbol(by: .value("Richtung", d.dir.label))
            }
            .chartForegroundStyleScale(directionColors)
            .chartYAxisLabel("min")
        }
    }
}

struct WorstPatterns: View {
    @EnvironmentObject var model: AppModel
    let stats: [GroupStat]
    var body: some View {
        let worst = stats.filter { $0.summary.trips >= 3 && $0.summary.punctuality != nil }
            .sorted { ($0.summary.punctuality ?? 1) < ($1.summary.punctuality ?? 1) }
            .prefix(6)
        if worst.isEmpty {
            Text("Noch zu wenige Daten.").foregroundStyle(.secondary)
        } else {
            Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 6) {
                GridRow {
                    Text("Richtung").bold(); Text("Verbindung").bold(); Text("Fahrten").bold()
                    Text("Pünktlich").bold(); Text("Ø Verspätung").bold(); Text("Anschluss verpasst").bold()
                }.font(.caption).foregroundStyle(.secondary)
                ForEach(Array(worst)) { g in
                    GridRow {
                        Text(g.dir?.label ?? "")
                        Text(g.label).monospacedDigit()
                        Text("\(g.summary.trips)").monospacedDigit()
                        Text(F.pct(g.summary.punctuality)).foregroundStyle(rateColor(g.summary.punctuality))
                        Text(F.minutes(g.summary.meanDelay)).monospacedDigit()
                        Text(F.pct(g.summary.missedRate))
                    }
                }
            }
        }
    }
}
