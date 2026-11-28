import Foundation

/// Ergebnis des Einlesens einer Logdatei.
public struct ParseResult: Sendable {
    public var records: [LogRecord] = []
    public var events: [DeviceEvent] = []
    /// Zeilen, die weder Messung noch Ereignis waren (leer, Kommentar, unvollständig).
    public var skipped: Int = 0
    /// Die ersten Fehlermeldungen (max. 20) zur Anzeige.
    public var errors: [String] = []

    public init() {}
}

/// Liest das Log des NodeMCU (Format: docs/log-format.md, JSON Lines v1).
///
/// Der Parser ist absichtlich tolerant: Feldnamen werden über `aliases` zugeordnet,
/// Zeitangaben dürfen Unix-Sekunden, Unix-Millisekunden oder ISO-8601 sein.
/// Ändert sich das Firmware-Format, reicht meist eine Anpassung der Alias-Tabelle.
public enum LogParser {

    /// Kanonischer Feldname → akzeptierte Schlüssel im Log (erster Treffer gewinnt).
    public static let aliases: [String: [String]] = [
        "ts":   ["ts", "t", "time", "timestamp"],
        "dir":  ["dir", "direction", "richtung"],
        "cid":  ["cid", "trip", "tripId", "fahrt"],
        "leg":  ["leg", "idx"],
        "legs": ["legs", "nlegs"],
        "line": ["line", "ln", "linie", "label"],
        "type": ["type", "ty", "typ", "product"],
        "from": ["from", "von", "stop"],
        "to":   ["to", "nach"],
        "dest": ["dest", "destination", "ziel"],
        "dp":   ["dp", "plannedDeparture", "sollAb"],
        "dd":   ["dd", "depDelay", "departureDelay", "delay"],
        "ap":   ["ap", "plannedArrival", "sollAn"],
        "ad":   ["ad", "arrDelay", "arrivalDelay"],
        "rd":   ["rd", "realDeparture", "istAb"],
        "ra":   ["ra", "realArrival", "istAn"],
        "cx":   ["cx", "cancelled", "canceled", "ausfall"],
        "walk": ["walk", "w", "fussweg"],
        "rt":   ["rt", "realtime", "realTime"],
        "pl":   ["pl", "platform", "gleis"],
        "ev":   ["ev", "event"],
        "msg":  ["msg", "message"]
    ]

    public static func parse(data: Data) -> ParseResult {
        let text = String(decoding: data, as: UTF8.self)
        return parse(text: text)
    }

    public static func parse(text: String) -> ParseResult {
        var result = ParseResult()
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)

        // Auch ein JSON-Array mit Objekten wird akzeptiert.
        if trimmed.hasPrefix("["),
           let arr = try? JSONSerialization.jsonObject(with: Data(trimmed.utf8)) as? [[String: Any]] {
            for (i, obj) in arr.enumerated() { handle(obj, lineNo: i + 1, into: &result) }
            return result
        }

        var lineNo = 0
        for raw in trimmed.split(omittingEmptySubsequences: false, whereSeparator: { $0 == "\n" || $0 == "\r\n" }) {
            lineNo += 1
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") || line.hasPrefix("//") { result.skipped += 1; continue }
            guard let obj = (try? JSONSerialization.jsonObject(with: Data(line.utf8))) as? [String: Any] else {
                result.skipped += 1
                note("Zeile \(lineNo): kein gültiges JSON", into: &result)
                continue
            }
            handle(obj, lineNo: lineNo, into: &result)
        }
        return result
    }

    // MARK: - Intern

    private static func note(_ s: String, into result: inout ParseResult) {
        if result.errors.count < 20 { result.errors.append(s) }
    }

    private static func value(_ obj: [String: Any], _ field: String) -> Any? {
        for k in aliases[field] ?? [field] {
            if let v = obj[k], !(v is NSNull) { return v }
        }
        return nil
    }

    private static func handle(_ obj: [String: Any], lineNo: Int, into result: inout ParseResult) {
        let ts = date(value(obj, "ts"))

        // Ereigniszeile (boot, err, …)
        if let ev = string(value(obj, "ev")), value(obj, "cid") == nil {
            if let ts {
                result.events.append(DeviceEvent(ts: ts, ev: ev, msg: string(value(obj, "msg"))))
            } else {
                result.skipped += 1
            }
            return
        }

        guard let ts else {
            result.skipped += 1; note("Zeile \(lineNo): Zeitstempel fehlt", into: &result); return
        }
        guard let dir = direction(value(obj, "dir")) else {
            result.skipped += 1; note("Zeile \(lineNo): Richtung fehlt/unbekannt", into: &result); return
        }
        guard let dp = date(value(obj, "dp")) else {
            result.skipped += 1; note("Zeile \(lineNo): geplante Abfahrt fehlt", into: &result); return
        }
        let line = string(value(obj, "line")) ?? "?"
        let leg = int(value(obj, "leg")) ?? 0
        // Ohne Verbindungs-ID: einzelne Abfahrt als eigene Verbindung behandeln.
        let cid = string(value(obj, "cid")) ?? "\(line)@\(Int(dp.timeIntervalSince1970))"

        let ap = date(value(obj, "ap"))
        var dd = int(value(obj, "dd"))
        var ad = int(value(obj, "ad"))
        if dd == nil, let rd = date(value(obj, "rd")) { dd = Int((rd.timeIntervalSince(dp) / 60).rounded()) }
        if ad == nil, let ap, let ra = date(value(obj, "ra")) { ad = Int((ra.timeIntervalSince(ap) / 60).rounded()) }

        let rec = LogRecord(
            ts: ts, dir: dir, cid: cid, leg: leg, legs: int(value(obj, "legs")),
            line: line, type: string(value(obj, "type")),
            from: string(value(obj, "from")) ?? "?", to: string(value(obj, "to")) ?? "?",
            dest: string(value(obj, "dest")),
            plannedDeparture: dp, departureDelay: dd, plannedArrival: ap, arrivalDelay: ad,
            cancelled: bool(value(obj, "cx")) ?? false, walk: int(value(obj, "walk")) ?? 0,
            realtime: bool(value(obj, "rt")), platform: string(value(obj, "pl")))
        result.records.append(rec)
    }

    static func string(_ v: Any?) -> String? {
        switch v {
        case let s as String: return s.isEmpty ? nil : s
        case let n as NSNumber: return n.stringValue
        default: return nil
        }
    }

    static func int(_ v: Any?) -> Int? {
        switch v {
        case let n as NSNumber: return Int(n.doubleValue.rounded())
        case let s as String: return Double(s.replacingOccurrences(of: ",", with: ".")).map { Int($0.rounded()) }
        default: return nil
        }
    }

    static func bool(_ v: Any?) -> Bool? {
        switch v {
        case let n as NSNumber: return n.doubleValue != 0
        case let s as String:
            let l = s.lowercased()
            if ["1", "true", "ja", "yes", "y", "x"].contains(l) { return true }
            if ["0", "false", "nein", "no", "n", ""].contains(l) { return false }
            return nil
        default: return nil
        }
    }

    static func direction(_ v: Any?) -> Direction? {
        guard let s = string(v)?.lowercased() else { return nil }
        switch s {
        case "hin", "h", "0", "schule", "zur schule", "to_school", "out": return .hin
        case "rueck", "rück", "ruck", "r", "1", "heim", "nach hause", "home", "back": return .rueck
        default: return nil
        }
    }

    private static let isoFrac: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]; return f
    }()
    private static let iso: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime]; return f
    }()
    private static let localISO: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeFmt.timeZone
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        return f
    }()

    static func date(_ v: Any?) -> Date? {
        switch v {
        case let n as NSNumber:
            return epoch(n.doubleValue)
        case let s as String:
            if let d = Double(s) { return epoch(d) }
            if let d = isoFrac.date(from: s) ?? iso.date(from: s) { return d }
            // Ohne Zeitzone: Ortszeit Berlin annehmen
            let base = s.replacingOccurrences(of: " ", with: "T")
            return localISO.date(from: String(base.prefix(19)))
        default:
            return nil
        }
    }

    private static func epoch(_ x: Double) -> Date? {
        guard x > 0 else { return nil }
        return Date(timeIntervalSince1970: x > 100_000_000_000 ? x / 1000 : x)
    }
}
