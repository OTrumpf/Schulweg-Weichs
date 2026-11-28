import Foundation

/// Fahrtrichtung des Schulwegs.
public enum Direction: String, Codable, CaseIterable, Identifiable, Sendable {
    /// Dachau Bahnhof → Weichs, Realschule (morgens)
    case hin
    /// Weichs, Realschule → Dachau Bahnhof (mittags)
    case rueck

    public var id: String { rawValue }
    public var label: String { self == .hin ? "Hinfahrt" : "Rückfahrt" }
    public var longLabel: String { self == .hin ? "Hinfahrt (zur Schule)" : "Rückfahrt (nach Hause)" }
}

/// Eine Zeile aus dem Log des NodeMCU: Messung eines Fahrzeug-Teilstücks (Leg) einer Verbindung.
public struct LogRecord: Codable, Hashable, Sendable {
    public var ts: Date
    public var dir: Direction
    public var cid: String
    public var leg: Int
    public var legs: Int?
    public var line: String
    public var type: String?
    public var from: String
    public var to: String
    public var dest: String?
    public var plannedDeparture: Date
    public var departureDelay: Int?
    public var plannedArrival: Date?
    public var arrivalDelay: Int?
    public var cancelled: Bool
    public var walk: Int
    public var realtime: Bool?
    public var platform: String?

    public init(ts: Date, dir: Direction, cid: String, leg: Int, legs: Int? = nil, line: String, type: String? = nil,
                from: String, to: String, dest: String? = nil, plannedDeparture: Date, departureDelay: Int? = nil,
                plannedArrival: Date? = nil, arrivalDelay: Int? = nil, cancelled: Bool = false, walk: Int = 0,
                realtime: Bool? = nil, platform: String? = nil) {
        self.ts = ts; self.dir = dir; self.cid = cid; self.leg = leg; self.legs = legs; self.line = line
        self.type = type; self.from = from; self.to = to; self.dest = dest
        self.plannedDeparture = plannedDeparture; self.departureDelay = departureDelay
        self.plannedArrival = plannedArrival; self.arrivalDelay = arrivalDelay
        self.cancelled = cancelled; self.walk = walk; self.realtime = realtime; self.platform = platform
    }

    /// Schlüssel eines Teilstücks über alle Messungen hinweg.
    public var legKey: String { "\(dir.rawValue):\(cid)#\(leg)" }
    /// Schlüssel einer einzelnen Messung (zum Entdoppeln beim Zusammenführen).
    public var recordKey: String { "\(legKey)@\(Int(ts.timeIntervalSince1970))" }
}

/// Ereigniszeile der Firmware (z.B. Neustart, Fehler).
public struct DeviceEvent: Codable, Hashable, Sendable, Identifiable {
    public var ts: Date
    public var ev: String
    public var msg: String?
    public var id: String { "\(Int(ts.timeIntervalSince1970))-\(ev)-\(msg ?? "")" }

    public init(ts: Date, ev: String, msg: String? = nil) {
        self.ts = ts; self.ev = ev; self.msg = msg
    }
}

/// Ausgewertetes Teilstück (letzte Messung = Endwert).
public struct LegResult: Hashable, Sendable, Identifiable {
    public var tripID: String
    public var index: Int
    public var line: String
    public var type: String?
    public var from: String
    public var to: String
    public var plannedDeparture: Date
    public var departureDelay: Int?
    public var plannedArrival: Date?
    public var arrivalDelay: Int?
    public var cancelled: Bool
    public var walkBefore: Int
    public var platform: String?
    public var samples: Int
    public var firstSeen: Date
    public var lastSeen: Date
    public var maxDepartureDelay: Int?

    public var id: String { "\(tripID)#\(index)" }
    public var realDeparture: Date { plannedDeparture.addingTimeInterval(Double((departureDelay ?? 0) * 60)) }
    public var realArrival: Date? {
        guard let a = plannedArrival else { return nil }
        return a.addingTimeInterval(Double((arrivalDelay ?? departureDelay ?? 0) * 60))
    }
    /// Ankunftsverspätung; ohne Angabe wird die Abfahrtsverspätung übernommen.
    public var effectiveArrivalDelay: Int? { arrivalDelay ?? departureDelay }
}

public enum TransferStatus: String, Codable, CaseIterable, Sendable {
    case ok, knapp, verpasst, unbekannt

    public var label: String {
        switch self {
        case .ok: return "OK"
        case .knapp: return "Knapp"
        case .verpasst: return "Verpasst"
        case .unbekannt: return "Unbekannt"
        }
    }
}

/// Ein Umstieg zwischen zwei Fahrzeug-Teilstücken einer Verbindung.
public struct TransferResult: Hashable, Sendable, Identifiable {
    public var tripID: String
    public var dir: Direction
    public var serviceDay: Date
    public var index: Int            // Index des Anschluss-Legs
    public var station: String
    public var fromLine: String
    public var toLine: String
    public var walk: Int
    /// Geplanter Puffer nach Abzug des Fußwegs (Minuten).
    public var plannedBuffer: Int?
    /// Tatsächlicher Puffer nach Abzug des Fußwegs (Minuten), negativ = Anschluss weg.
    public var realBuffer: Int?
    public var feederDelay: Int?
    public var connectingDelay: Int?
    public var plannedFeederArrival: Date?
    public var status: TransferStatus

    public var id: String { "\(tripID)#T\(index)" }
    /// Ort + Linienpaar, z.B. "Röhrmoos: S2 → 791"
    public var pointKey: String { "\(station): \(fromLine) → \(toLine)" }
}

/// Eine ausgewertete Verbindung an einem Tag.
public struct Trip: Hashable, Sendable, Identifiable {
    public var id: String
    public var cid: String
    public var dir: Direction
    public var serviceDay: Date
    public var legs: [LegResult]
    public var transfers: [TransferResult]
    public var expectedLegs: Int
    /// Ankunft inkl. Ersatzanschluss, falls ein Umstieg verpasst wurde.
    public var effectiveArrival: Date?
    /// Linie des Ersatzanschlusses (wenn gefunden).
    public var replacementLine: String?

    public var first: LegResult { legs[0] }
    public var last: LegResult { legs[legs.count - 1] }
    public var isComplete: Bool { legs.count >= expectedLegs }
    public var cancelled: Bool { legs.contains { $0.cancelled } }
    public var missedTransfer: Bool { transfers.contains { $0.status == .verpasst } }
    public var tightTransfer: Bool { transfers.contains { $0.status == .knapp } }
    public var plannedDeparture: Date { first.plannedDeparture }
    public var plannedArrival: Date? { last.plannedArrival }
    public var departureDelay: Int? { first.departureDelay }
    public var arrivalDelay: Int? { last.effectiveArrivalDelay }
    public var realArrival: Date? { last.realArrival }
    public var lines: [String] { legs.map(\.line) }
    public var minBuffer: Int? { transfers.compactMap(\.realBuffer).min() }

    /// Verspätung am Ziel aus Sicht des Fahrgasts: inkl. verpasstem Anschluss.
    public var passengerDelay: Int? {
        guard let planned = plannedArrival else { return nil }
        if missedTransfer {
            guard let eff = effectiveArrival else { return nil }
            return Int((eff.timeIntervalSince(planned) / 60).rounded())
        }
        return arrivalDelay
    }

    /// Wiederkehrendes Verbindungsmuster über Tage hinweg, z.B. "07:12 S2 → 791".
    public var patternKey: String {
        "\(TimeFmt.hm(plannedDeparture)) \(lines.joined(separator: " → "))"
    }
}
