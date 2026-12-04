import SwiftUI
import Charts
import SchulwegCore

/// Trends nach Wochentag, Abfahrtszeit und Kalenderwoche.
struct TrendsView: View {
    @EnvironmentObject var model: AppModel
    @State private var slot = 15

    var body: some View {
        let trips = model.trips
        let weekdays = Stats.byWeekday(trips, settings: model.settings)
        let slots = Stats.byTimeSlot(trips, slotMinutes: slot, settings: model.settings)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Card(title: "Nach Wochentag", subtitle: "Ø Verspätung am Ziel und Pünktlichkeit") {
                    HStack(alignment: .top, spacing: 16) {
                        GroupBarChart(stats: weekdays, metric: .meanDelay, domain: Array(TimeFmt.weekdayNames.prefix(5)))
                        GroupBarChart(stats: weekdays, metric: .punctuality, domain: Array(TimeFmt.weekdayNames.prefix(5)))
                    }
                    .frame(height: 220)
                }
                Card(title: "Nach geplanter Abfahrtszeit",
                     subtitle: "Aufzeichnung an Schultagen 06:00–08:00 (Hin) und 12:30–14:00 (Rück)") {
                    Picker("Zeitfenster", selection: $slot) {
                        Text("10 min").tag(10); Text("15 min").tag(15); Text("30 min").tag(30)
                    }
                    .pickerStyle(.segmented).frame(width: 240)
                    HStack(alignment: .top, spacing: 16) {
                        GroupBarChart(stats: slots, metric: .meanDelay, domain: nil)
                        GroupBarChart(stats: slots, metric: .missed, domain: nil)
                    }
                    .frame(height: 220)
                }
                Card(title: "Nach Kalenderwoche", subtitle: "Entwicklung über das Schuljahr") {
                    WeeklyChart(trips: trips, settings: model.settings).frame(height: 220)
                }
                Card(title: "Wochentag × Abfahrtszeit", subtitle: "Ø Verspätung am Ziel (Heatmap, 30-min-Fenster)") {
                    Heatmap(trips: trips).frame(height: 240)
                }
            }
            .padding(20)
        }
    }
}

enum GroupMetric {
    case meanDelay, punctuality, missed
    var title: String {
        switch self {
        case .meanDelay: return "Ø Verspätung (min)"
        case .punctuality: return "Pünktlichkeit (%)"
        case .missed: return "Anschluss verpasst (%)"
        }
    }
    func value(_ s: Summary) -> Double? {
        switch self {
        case .meanDelay: return s.meanDelay
        case .punctuality: return s.punctuality.map { $0 * 100 }
        case .missed: return s.missedRate.map { $0 * 100 }
        }
    }
}

struct GroupBarChart: View {
    let stats: [GroupStat]
    let metric: GroupMetric
    let domain: [String]?

    var body: some View {
        let rows = stats.filter { metric.value($0.summary) != nil }
        VStack(alignment: .leading) {
            Text(metric.title).font(.caption).foregroundStyle(.secondary)
            Chart(rows) { g in
                BarMark(x: .value("Gruppe", g.label), y: .value(metric.title, metric.value(g.summary) ?? 0))
                    .foregroundStyle(by: .value("Richtung", g.dir?.label ?? ""))
                    .position(by: .value("Richtung", g.dir?.label ?? ""))
            }
            .chartForegroundStyleScale(directionColors)
            .chartXScale(domain: domain ?? orderedLabels(rows))
        }
    }

    private func orderedLabels(_ rows: [GroupStat]) -> [String] {
        var seen = Set<String>()
        return rows.sorted { $0.sortIndex < $1.sortIndex }.map(\.label).filter { seen.insert($0).inserted }
    }
}

struct WeeklyChart: View {
    let trips: [Trip]
    let settings: AnalysisSettings

    struct Row: Identifiable {
        let week: Date
        let dir: Direction
        let mean: Double
        let punctuality: Double
        var id: String { "\(dir.rawValue)\(week.timeIntervalSince1970)" }
    }

    var body: some View {
        Chart(rows) { r in
            LineMark(x: .value("Woche", r.week, unit: .weekOfYear), y: .value("Ø Verspätung", r.mean))
                .foregroundStyle(by: .value("Richtung", r.dir.label))
                .symbol(by: .value("Richtung", r.dir.label))
        }
        .chartForegroundStyleScale(directionColors)
        .chartYAxisLabel("Ø min")
    }

    private var rows: [Row] {
        let cal = TimeFmt.calendar
        var groups: [String: (Date, Direction, [Trip])] = [:]
        for t in trips {
            guard let wk = cal.dateInterval(of: .weekOfYear, for: t.serviceDay)?.start else { continue }
            let k = "\(t.dir.rawValue)\(wk.timeIntervalSince1970)"
            if groups[k] == nil { groups[k] = (wk, t.dir, []) }
            groups[k]?.2.append(t)
        }
        return groups.values.compactMap { g in
            let s = Stats.summary(g.2, settings: settings)
            guard let m = s.meanDelay else { return nil }
            return Row(week: g.0, dir: g.1, mean: m, punctuality: s.punctuality ?? 0)
        }.sorted { $0.week < $1.week }
    }
}

struct Heatmap: View {
    let trips: [Trip]

    struct Cell: Identifiable {
        let weekday: String
        let slot: String
        let mean: Double
        let count: Int
        var id: String { weekday + slot }
    }

    var body: some View {
        let cells = self.cells
        Chart(cells) { c in
            RectangleMark(x: .value("Abfahrt", c.slot), y: .value("Tag", c.weekday))
                .foregroundStyle(by: .value("Ø Verspätung", c.mean))
                .annotation(position: .overlay) {
                    Text(String(format: "%.1f", c.mean).replacingOccurrences(of: ".", with: ","))
                        .font(.caption2).foregroundStyle(.white)
                }
        }
        .chartForegroundStyleScale(range: Gradient(colors: [.green, .yellow, .orange, .red]))
        .chartYScale(domain: Array(TimeFmt.weekdayNames.prefix(5)))
        .chartXScale(domain: slots(cells))
    }

    private func slots(_ cells: [Cell]) -> [String] {
        Array(Set(cells.map(\.slot))).sorted()
    }

    private var cells: [Cell] {
        var g: [String: [Int]] = [:]
        for t in trips where !t.cancelled {
            guard let d = t.passengerDelay else { continue }
            let w = TimeFmt.weekdayIndex(t.serviceDay)
            guard w <= 5 else { continue }
            let m = TimeFmt.minuteOfDay(t.plannedDeparture) / 30 * 30
            g["\(TimeFmt.weekdayName(w))|\(TimeFmt.hmString(minuteOfDay: m))", default: []].append(d)
        }
        return g.map { k, v in
            let parts = k.split(separator: "|").map(String.init)
            return Cell(weekday: parts[0], slot: parts[1], mean: Stats.mean(v) ?? 0, count: v.count)
        }
    }
}
