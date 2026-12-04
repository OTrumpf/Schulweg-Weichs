import Foundation

/// Einstellungen der Auswertung.
public struct AnalysisSettings: Codable, Equatable, Sendable {
    /// Ankunft gilt als pünktlich bis einschließlich dieser Verspätung (Minuten).
    public var punctualThreshold: Int = 3
    /// Umstieg gilt als knapp, wenn der tatsächliche Puffer (nach Fußweg) unter diesem Wert liegt.
    public var tightBuffer: Int = 2
    /// Umstieg gilt als verpasst, wenn der tatsächliche Puffer kleiner als dieser Wert ist.
    public var missedBelow: Int = 0
    /// Späteste gewünschte Ankunft an der Schule (Minuten seit Mitternacht), Standard 07:50.
    public var schoolArrivalDeadline: Int = 7 * 60 + 50
    /// Nur Verbindungen werten, bei denen alle Teilstücke im Log vorkommen.
    public var onlyCompleteTrips: Bool = false

    public init() {}
}

/// Baut aus den Rohmessungen die ausgewerteten Verbindungen.
public enum TripBuilder {

    public static func build(records: [LogRecord], settings: AnalysisSettings = AnalysisSettings()) -> [Trip] {
        // 1) Messungen je Teilstück sammeln, letzte Messung ist der Endwert.
        var byLeg: [String: [LogRecord]] = [:]
        for r in records { byLeg[r.legKey, default: []].append(r) }

        var legsByTrip: [String: [(LegResult, LogRecord)]] = [:]
        for (_, recs) in byLeg {
            let sorted = recs.sorted { $0.ts < $1.ts }
            guard let last = sorted.last, let firstRec = sorted.first else { continue }
            let tripID = "\(last.dir.rawValue):\(last.cid)"
            let maxDD = sorted.compactMap(\.departureDelay).max()
            // Werte, die in der letzten Zeile fehlen, aus früheren Zeilen übernehmen.
            let plannedArrival = sorted.last(where: { $0.plannedArrival != nil })?.plannedArrival
            let depDelay = last.departureDelay ?? sorted.last(where: { $0.departureDelay != nil })?.departureDelay
            let arrDelay = last.arrivalDelay ?? sorted.last(where: { $0.arrivalDelay != nil })?.arrivalDelay
            let leg = LegResult(
                tripID: tripID, index: last.leg, line: last.line, type: last.type,
                from: last.from, to: last.to, plannedDeparture: last.plannedDeparture,
                departureDelay: depDelay, plannedArrival: plannedArrival, arrivalDelay: arrDelay,
                cancelled: last.cancelled, walkBefore: last.walk, platform: last.platform,
                samples: sorted.count, firstSeen: firstRec.ts, lastSeen: last.ts, maxDepartureDelay: maxDD)
            legsByTrip[tripID, default: []].append((leg, last))
        }

        // 2) Verbindungen zusammensetzen, Umstiege berechnen.
        var trips: [Trip] = []
        for (tripID, items) in legsByTrip {
            let sorted = items.sorted { $0.0.index < $1.0.index }
            let legs = sorted.map { $0.0 }
            guard let firstRec = sorted.first?.1 else { continue }
            let expected = max(sorted.compactMap { $0.1.legs }.max() ?? legs.count, legs.count)
            let day = TimeFmt.startOfDay(legs[0].plannedDeparture)
            var transfers: [TransferResult] = []
            if legs.count > 1 {
                for i in 1..<legs.count {
                    transfers.append(transfer(from: legs[i - 1], to: legs[i], tripID: tripID,
                                              dir: firstRec.dir, day: day, settings: settings))
                }
            }
            trips.append(Trip(id: tripID, cid: firstRec.cid, dir: firstRec.dir, serviceDay: day,
                              legs: legs, transfers: transfers, expectedLegs: expected,
                              effectiveArrival: nil, replacementLine: nil))
        }

        if settings.onlyCompleteTrips { trips.removeAll { !$0.isComplete } }

        // 3) Für verpasste Anschlüsse den nächsten erreichbaren Ersatz suchen.
        resolveReplacements(&trips)

        return trips.sorted { $0.plannedDeparture < $1.plannedDeparture }
    }

    static func transfer(from a: LegResult, to b: LegResult, tripID: String, dir: Direction,
                         day: Date, settings: AnalysisSettings) -> TransferResult {
        var plannedBuffer: Int?
        var realBuffer: Int?
        if let pa = a.plannedArrival {
            plannedBuffer = minutes(b.plannedDeparture.timeIntervalSince(pa)) - b.walkBefore
        }
        if let ra = a.realArrival {
            realBuffer = minutes(b.realDeparture.timeIntervalSince(ra)) - b.walkBefore
        }
        let status: TransferStatus
        if a.cancelled || b.cancelled {
            status = .unbekannt
        } else if let rb = realBuffer {
            status = rb < settings.missedBelow ? .verpasst : (rb < settings.tightBuffer ? .knapp : .ok)
        } else {
            status = .unbekannt
        }
        return TransferResult(
            tripID: tripID, dir: dir, serviceDay: day, index: b.index, station: b.from,
            fromLine: a.line, toLine: b.line, walk: b.walkBefore,
            plannedBuffer: plannedBuffer, realBuffer: realBuffer,
            feederDelay: a.effectiveArrivalDelay, connectingDelay: b.departureDelay,
            plannedFeederArrival: a.plannedArrival, status: status)
    }

    /// Sucht für jede Verbindung mit verpasstem Anschluss die nächste Fahrt ab dem Umstiegsort
    /// zum selben Ziel-Halt (gleicher Tag, gleiche Richtung) und setzt die effektive Ankunft.
    static func resolveReplacements(_ trips: inout [Trip]) {
        // Kandidaten: alle nicht ausgefallenen Teilstücke, gruppiert nach Tag/Richtung/Start/Ziel
        struct Cand { let dep: Date; let arr: Date; let line: String }
        var index: [String: [Cand]] = [:]
        for t in trips {
            for l in t.legs where !l.cancelled {
                guard let arr = l.realArrival else { continue }
                let k = "\(t.dir.rawValue)|\(TimeFmt.isoDay(t.serviceDay))|\(l.from)|\(l.to)"
                index[k, default: []].append(Cand(dep: l.realDeparture, arr: arr, line: l.line))
            }
        }
        for k in index.keys { index[k]?.sort { $0.dep < $1.dep } }

        for ti in trips.indices {
            let t = trips[ti]
            guard let missed = t.transfers.first(where: { $0.status == .verpasst }),
                  let feederPos = t.legs.firstIndex(where: { $0.index == missed.index }).map({ $0 - 1 }),
                  feederPos >= 0, let feederArr = t.legs[feederPos].realArrival else { continue }
            // Nur wenn der verpasste Anschluss das letzte Teilstück ist, kennen wir die Ankunft sicher.
            let target = t.legs[feederPos + 1]
            guard target.id == t.last.id else { continue }
            let earliest = feederArr.addingTimeInterval(Double(target.walkBefore * 60))
            let k = "\(t.dir.rawValue)|\(TimeFmt.isoDay(t.serviceDay))|\(target.from)|\(target.to)"
            if let c = index[k]?.first(where: { $0.dep >= earliest }) {
                trips[ti].effectiveArrival = c.arr
                trips[ti].replacementLine = c.line
            }
        }
    }

    static func minutes(_ seconds: TimeInterval) -> Int { Int((seconds / 60).rounded()) }
}
