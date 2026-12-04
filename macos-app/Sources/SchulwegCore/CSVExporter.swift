import Foundation

/// CSV-Export (Semikolon-getrennt, UTF-8 mit BOM – öffnet sich direkt in Numbers/Excel mit deutscher Einstellung).
public enum CSVExporter {

    public static func trips(_ trips: [Trip]) -> String {
        var rows: [[String]] = [[
            "Datum", "Wochentag", "Richtung", "Verbindung", "Linien",
            "Soll-Abfahrt", "Ist-Abfahrt", "Abfahrtsverspätung (min)",
            "Soll-Ankunft", "Ist-Ankunft", "Ankunftsverspätung (min)",
            "Ausfall", "Umstiege", "Min. Umstiegspuffer (min)", "Anschluss verpasst",
            "Ersatzlinie", "Effektive Ankunft", "Verspätung Fahrgast (min)", "Vollständig", "Messungen"
        ]]
        for t in trips {
            rows.append([
                TimeFmt.date(t.serviceDay),
                TimeFmt.weekdayName(TimeFmt.weekdayIndex(t.serviceDay)),
                t.dir.label,
                t.patternKey,
                t.lines.joined(separator: " > "),
                TimeFmt.hm(t.plannedDeparture),
                TimeFmt.hm(t.first.realDeparture),
                num(t.departureDelay),
                t.plannedArrival.map(TimeFmt.hm) ?? "",
                t.realArrival.map(TimeFmt.hm) ?? "",
                num(t.arrivalDelay),
                t.cancelled ? "ja" : "nein",
                String(t.transfers.count),
                num(t.minBuffer),
                t.missedTransfer ? "ja" : "nein",
                t.replacementLine ?? "",
                t.effectiveArrival.map(TimeFmt.hm) ?? "",
                num(t.passengerDelay),
                t.isComplete ? "ja" : "nein",
                String(t.legs.map(\.samples).reduce(0, +))
            ])
        }
        return encode(rows)
    }

    public static func transfers(_ trips: [Trip]) -> String {
        var rows: [[String]] = [[
            "Datum", "Wochentag", "Richtung", "Verbindung", "Umstieg an", "Von Linie", "Zu Linie",
            "Fußweg (min)", "Puffer Soll (min)", "Puffer Ist (min)",
            "Verspätung Zubringer (min)", "Verspätung Anschluss (min)", "Status"
        ]]
        for t in trips {
            for tr in t.transfers {
                rows.append([
                    TimeFmt.date(t.serviceDay),
                    TimeFmt.weekdayName(TimeFmt.weekdayIndex(t.serviceDay)),
                    t.dir.label, t.patternKey, tr.station, tr.fromLine, tr.toLine,
                    String(tr.walk), num(tr.plannedBuffer), num(tr.realBuffer),
                    num(tr.feederDelay), num(tr.connectingDelay), tr.status.label
                ])
            }
        }
        return encode(rows)
    }

    public static func legs(_ trips: [Trip]) -> String {
        var rows: [[String]] = [[
            "Datum", "Richtung", "Verbindung", "Teilstück", "Linie", "Typ", "Von", "Nach", "Steig",
            "Soll-Abfahrt", "Abfahrtsverspätung (min)", "Max. Abfahrtsverspätung (min)",
            "Soll-Ankunft", "Ankunftsverspätung (min)", "Ausfall", "Fußweg davor (min)",
            "Messungen", "Erste Messung", "Letzte Messung"
        ]]
        for t in trips {
            for l in t.legs {
                rows.append([
                    TimeFmt.date(t.serviceDay), t.dir.label, t.patternKey, String(l.index + 1),
                    l.line, l.type ?? "", l.from, l.to, l.platform ?? "",
                    TimeFmt.hm(l.plannedDeparture), num(l.departureDelay), num(l.maxDepartureDelay),
                    l.plannedArrival.map(TimeFmt.hm) ?? "", num(l.arrivalDelay),
                    l.cancelled ? "ja" : "nein", String(l.walkBefore), String(l.samples),
                    TimeFmt.dateTime(l.firstSeen), TimeFmt.dateTime(l.lastSeen)
                ])
            }
        }
        return encode(rows)
    }

    public static func data(_ csv: String) -> Data {
        Data([0xEF, 0xBB, 0xBF]) + Data(csv.utf8)
    }

    static func num(_ v: Int?) -> String { v.map(String.init) ?? "" }

    static func encode(_ rows: [[String]]) -> String {
        rows.map { $0.map(escape).joined(separator: ";") }.joined(separator: "\r\n") + "\r\n"
    }

    static func escape(_ s: String) -> String {
        if s.contains(where: { $0 == ";" || $0 == "\"" || $0 == "\n" || $0 == "\r" }) {
            return "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return s
    }
}
