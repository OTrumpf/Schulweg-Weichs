import Foundation

/// Kennzahlen für eine Menge von Verbindungen.
public struct Summary: Sendable, Equatable {
    public var trips = 0
    public var days = 0
    public var cancelled = 0
    /// Fahrten mit Echtzeit-Ankunftsverspätung (nicht ausgefallen)
    public var measured = 0
    public var punctual = 0
    public var meanDelay: Double?
    public var medianDelay: Double?
    public var p90Delay: Double?
    public var maxDelay: Int?
    public var transfers = 0
    public var transfersMissed = 0
    public var transfersTight = 0
    public var meanBuffer: Double?
    /// Hinfahrt: planmäßig rechtzeitige Fahrten, die tatsächlich zu spät zur Schule kamen.
    public var lateForSchool = 0
    public var plannedInTimeForSchool = 0

    public var punctuality: Double? { measured > 0 ? Double(punctual) / Double(measured) : nil }
    public var cancelRate: Double? { trips > 0 ? Double(cancelled) / Double(trips) : nil }
    public var missedRate: Double? { transfers > 0 ? Double(transfersMissed) / Double(transfers) : nil }
    public var tightRate: Double? { transfers > 0 ? Double(transfersTight) / Double(transfers) : nil }
    public var lateForSchoolRate: Double? {
        plannedInTimeForSchool > 0 ? Double(lateForSchool) / Double(plannedInTimeForSchool) : nil
    }
}

/// Kennzahlen einer Gruppe (Wochentag, Zeitfenster, Linie, Verbindungsmuster …).
public struct GroupStat: Identifiable, Sendable, Equatable {
    public var id: String { "\(dir?.rawValue ?? "alle")|\(key)" }
    public var key: String
    public var label: String
    public var sortIndex: Int
    public var dir: Direction?
    public var summary: Summary
}

public struct DelayBin: Identifiable, Sendable, Equatable {
    public var id: String { "\(dir.rawValue)|\(order)" }
    public var order: Int
    public var label: String
    public var dir: Direction
    public var count: Int
}

public struct LineStat: Identifiable, Sendable, Equatable {
    public var id: String { "\(dir.rawValue)|\(line)|\(from)" }
    public var line: String
    public var from: String
    public var dir: Direction
    public var count: Int
    public var cancelled: Int
    public var meanDepartureDelay: Double?
    public var meanArrivalDelay: Double?
    public var p90ArrivalDelay: Double?
    public var maxDelay: Int?
}

public struct TransferPointStat: Identifiable, Sendable, Equatable {
    public var id: String { "\(dir.rawValue)|\(key)" }
    public var key: String
    public var station: String
    public var fromLine: String
    public var toLine: String
    public var dir: Direction
    public var count: Int
    public var walk: Int
    public var plannedBuffer: Double?
    public var meanBuffer: Double?
    public var minBuffer: Int?
    public var meanFeederDelay: Double?
    public var tight: Int
    public var missed: Int
    public var unknown: Int

    public var missedRate: Double? {
        let n = count - unknown
        return n > 0 ? Double(missed) / Double(n) : nil
    }
    public var tightRate: Double? {
        let n = count - unknown
        return n > 0 ? Double(tight) / Double(n) : nil
    }
}

public struct DailyStat: Identifiable, Sendable, Equatable {
    public var id: String { "\(dir.rawValue)|\(TimeFmt.isoDay(day))" }
    public var day: Date
    public var dir: Direction
    public var summary: Summary
}

public enum Stats {

    public static func summary(_ trips: [Trip], settings: AnalysisSettings = AnalysisSettings()) -> Summary {
        var s = Summary()
        s.trips = trips.count
        s.days = Set(trips.map { TimeFmt.isoDay($0.serviceDay) }).count
        s.cancelled = trips.filter(\.cancelled).count
        let delays = trips.filter { !$0.cancelled }.compactMap(\.passengerDelay)
        s.measured = delays.count
        s.punctual = delays.filter { $0 <= settings.punctualThreshold }.count
        s.meanDelay = mean(delays)
        s.medianDelay = quantile(delays, 0.5)
        s.p90Delay = quantile(delays, 0.9)
        s.maxDelay = delays.max()
        let tr = trips.flatMap(\.transfers).filter { $0.status != .unbekannt }
        s.transfers = tr.count
        s.transfersMissed = tr.filter { $0.status == .verpasst }.count
        s.transfersTight = tr.filter { $0.status == .knapp }.count
        s.meanBuffer = mean(tr.compactMap(\.realBuffer))

        for t in trips where t.dir == .hin && !t.cancelled {
            guard let pa = t.plannedArrival, TimeFmt.minuteOfDay(pa) <= settings.schoolArrivalDeadline else { continue }
            s.plannedInTimeForSchool += 1
            let actual: Date? = t.missedTransfer ? t.effectiveArrival : t.realArrival
            // Verpasster Anschluss ohne bekannten Ersatz zählt als zu spät.
            if let a = actual {
                let deadline = TimeFmt.startOfDay(a).addingTimeInterval(Double(settings.schoolArrivalDeadline * 60))
                if a > deadline { s.lateForSchool += 1 }
            } else if t.missedTransfer {
                s.lateForSchool += 1
            }
        }
        return s
    }

    /// Verteilung der Ankunftsverspätung (aus Fahrgastsicht) je Richtung.
    public static func histogram(_ trips: [Trip]) -> [DelayBin] {
        let bins: [(String, (Int) -> Bool)] = [
            ("zu früh", { $0 < 0 }),
            ("0", { $0 == 0 }),
            ("1", { $0 == 1 }),
            ("2", { $0 == 2 }),
            ("3", { $0 == 3 }),
            ("4–5", { (4...5).contains($0) }),
            ("6–10", { (6...10).contains($0) }),
            ("11–20", { (11...20).contains($0) }),
            (">20", { $0 > 20 })
        ]
        var out: [DelayBin] = []
        for dir in Direction.allCases {
            let ds = trips.filter { $0.dir == dir && !$0.cancelled }.compactMap(\.passengerDelay)
            guard !ds.isEmpty else { continue }
            for (i, b) in bins.enumerated() {
                out.append(DelayBin(order: i, label: b.0, dir: dir, count: ds.filter(b.1).count))
            }
            let cx = trips.filter { $0.dir == dir && $0.cancelled }.count
            out.append(DelayBin(order: bins.count, label: "Ausfall", dir: dir, count: cx))
        }
        return out
    }

    public static func byWeekday(_ trips: [Trip], settings: AnalysisSettings = AnalysisSettings()) -> [GroupStat] {
        group(trips, settings: settings) { t in
            let w = TimeFmt.weekdayIndex(t.plannedDeparture)
            return (String(w), TimeFmt.weekdayName(w), w)
        }
    }

    /// Nach geplanter Abfahrtszeit in Zeitfenstern (Standard 15 Minuten).
    public static func byTimeSlot(_ trips: [Trip], slotMinutes: Int = 15,
                                  settings: AnalysisSettings = AnalysisSettings()) -> [GroupStat] {
        group(trips, settings: settings) { t in
            let m = TimeFmt.minuteOfDay(t.plannedDeparture) / slotMinutes * slotMinutes
            return (String(m), TimeFmt.hmString(minuteOfDay: m), m)
        }
    }

    /// Nach wiederkehrender Verbindung (Abfahrtszeit + Linien).
    public static func byPattern(_ trips: [Trip], settings: AnalysisSettings = AnalysisSettings()) -> [GroupStat] {
        group(trips, settings: settings) { t in
            (t.patternKey, t.patternKey, TimeFmt.minuteOfDay(t.plannedDeparture))
        }
    }

    public static func daily(_ trips: [Trip], settings: AnalysisSettings = AnalysisSettings()) -> [DailyStat] {
        var groups: [String: [Trip]] = [:]
        for t in trips { groups["\(t.dir.rawValue)|\(TimeFmt.isoDay(t.serviceDay))", default: []].append(t) }
        return groups.values.compactMap { ts in
            guard let f = ts.first else { return nil }
            return DailyStat(day: f.serviceDay, dir: f.dir, summary: summary(ts, settings: settings))
        }.sorted { ($0.day, $0.dir.rawValue) < ($1.day, $1.dir.rawValue) }
    }

    /// Pünktlichkeit je Linie und Einstiegshalt (auf Ebene der Teilstücke).
    public static func byLine(_ trips: [Trip]) -> [LineStat] {
        // Teilstücke können in mehreren Verbindungen vorkommen → nach Fahrt entdoppeln.
        var seen = Set<String>()
        var groups: [String: [(Direction, LegResult)]] = [:]
        for t in trips {
            for l in t.legs {
                let uniq = "\(t.dir.rawValue)|\(l.line)|\(l.from)|\(l.plannedDeparture.timeIntervalSince1970)"
                guard seen.insert(uniq).inserted else { continue }
                groups["\(t.dir.rawValue)|\(l.line)|\(l.from)", default: []].append((t.dir, l))
            }
        }
        return groups.values.compactMap { items -> LineStat? in
            guard let firstItem = items.first else { return nil }
            let dir = firstItem.0, f = firstItem.1
            let ok = items.map { $0.1 }.filter { !$0.cancelled }
            let arr = ok.compactMap(\.effectiveArrivalDelay)
            return LineStat(line: f.line, from: f.from, dir: dir, count: items.count,
                            cancelled: items.count - ok.count,
                            meanDepartureDelay: mean(ok.compactMap(\.departureDelay)),
                            meanArrivalDelay: mean(arr), p90ArrivalDelay: quantile(arr, 0.9),
                            maxDelay: arr.max())
        }.sorted { ($0.dir.rawValue, $0.line, $0.from) < ($1.dir.rawValue, $1.line, $1.from) }
    }

    /// Auswertung je Umstiegspunkt (Ort + Linienpaar).
    public static func transferPoints(_ trips: [Trip]) -> [TransferPointStat] {
        var groups: [String: [TransferResult]] = [:]
        for t in trips {
            for tr in t.transfers { groups["\(tr.dir.rawValue)|\(tr.pointKey)", default: []].append(tr) }
        }
        return groups.values.compactMap { items -> TransferPointStat? in
            guard let f = items.first else { return nil }
            let known = items.filter { $0.status != .unbekannt }
            return TransferPointStat(
                key: f.pointKey, station: f.station, fromLine: f.fromLine, toLine: f.toLine, dir: f.dir,
                count: items.count, walk: f.walk,
                plannedBuffer: mean(items.compactMap(\.plannedBuffer)),
                meanBuffer: mean(known.compactMap(\.realBuffer)),
                minBuffer: known.compactMap(\.realBuffer).min(),
                meanFeederDelay: mean(known.compactMap(\.feederDelay)),
                tight: known.filter { $0.status == .knapp }.count,
                missed: known.filter { $0.status == .verpasst }.count,
                unknown: items.count - known.count)
        }.sorted { ($0.dir.rawValue, -$0.count) < ($1.dir.rawValue, -$1.count) }
    }

    // MARK: - Hilfen

    static func group(_ trips: [Trip], settings: AnalysisSettings,
                      key: (Trip) -> (String, String, Int)) -> [GroupStat] {
        var groups: [String: (String, Int, Direction, [Trip])] = [:]
        for t in trips {
            let (k, label, sort) = key(t)
            let gk = "\(t.dir.rawValue)|\(k)"
            if groups[gk] == nil { groups[gk] = (label, sort, t.dir, []) }
            groups[gk]?.3.append(t)
        }
        return groups.map { (gk, v) in
            GroupStat(key: String(gk.split(separator: "|", maxSplits: 1).last ?? ""), label: v.0,
                      sortIndex: v.1, dir: v.2, summary: summary(v.3, settings: settings))
        }.sorted { ($0.dir?.rawValue ?? "", $0.sortIndex, $0.label) < ($1.dir?.rawValue ?? "", $1.sortIndex, $1.label) }
    }

    public static func mean(_ xs: [Int]) -> Double? {
        xs.isEmpty ? nil : Double(xs.reduce(0, +)) / Double(xs.count)
    }

    /// Quantil mit linearer Interpolation (q zwischen 0 und 1).
    public static func quantile(_ xs: [Int], _ q: Double) -> Double? {
        guard !xs.isEmpty else { return nil }
        let s = xs.sorted()
        let pos = q * Double(s.count - 1)
        let lo = Int(pos.rounded(.down)), hi = Int(pos.rounded(.up))
        if lo == hi { return Double(s[lo]) }
        return Double(s[lo]) + (Double(s[hi]) - Double(s[lo])) * (pos - Double(lo))
    }
}
