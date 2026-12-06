import XCTest
@testable import SchulwegCore

final class SchulwegCoreTests: XCTestCase {

    // 2026-12-01 07:12 Berlin = 06:12 UTC
    let s2Dep = 1_796_105_520
    var s2Arr: Int { s2Dep + 7 * 60 }
    var busDep: Int { s2Dep + 11 * 60 }
    var busArr: Int { busDep + 14 * 60 }
    var cid: String { "S2@\(s2Dep)|704@\(busDep)" }

    func line(_ leg: Int, ts: Int, dd: Int?, ad: Int?, cx: Int = 0) -> String {
        let isBus = leg == 1
        let ddS = dd.map(String.init) ?? "null", adS = ad.map(String.init) ?? "null"
        return """
        {"v":1,"ts":\(ts),"dir":"hin","cid":"\(cid)","leg":\(leg),"legs":2,"line":"\(isBus ? "704" : "S2")","type":"\(isBus ? "REGIONAL_BUS" : "SBAHN")","from":"\(isBus ? "Röhrmoos" : "Dachau Bahnhof")","to":"\(isBus ? "Weichs, Realschule" : "Röhrmoos")","dp":\(isBus ? busDep : s2Dep),"dd":\(ddS),"ap":\(isBus ? busArr : s2Arr),"ad":\(adS),"cx":\(cx),"walk":\(isBus ? 2 : 0),"rt":1}
        """
    }

    func testParsesRecordsEventsAndSkipsGarbage() {
        let text = [
            #"{"v":1,"ts":1796100000,"ev":"boot"}"#,
            line(0, ts: s2Dep - 1200, dd: 0, ad: 0),
            "kaputt",
            "",
            line(1, ts: s2Dep - 1200, dd: 0, ad: 0)
        ].joined(separator: "\n")
        let r = LogParser.parse(text: text)
        XCTAssertEqual(r.records.count, 2)
        XCTAssertEqual(r.events.count, 1)
        XCTAssertEqual(r.events.first?.ev, "boot")
        XCTAssertEqual(r.skipped, 2)
        XCTAssertEqual(r.records[0].dir, .hin)
        XCTAssertEqual(r.records[1].walk, 2)
        XCTAssertEqual(r.records[1].plannedDeparture.timeIntervalSince1970, Double(busDep))
    }

    func testAcceptsAliasesIsoAndMilliseconds() {
        let text = #"{"time":"2026-12-01T07:00:00","direction":"rück","linie":"703","von":"Weichs, Realschule","nach":"Dachau Bahnhof","plannedDeparture":1796103900000,"delay":"4","ausfall":false}"#
        let r = LogParser.parse(text: text)
        XCTAssertEqual(r.records.count, 1)
        let rec = r.records[0]
        XCTAssertEqual(rec.dir, .rueck)
        XCTAssertEqual(rec.departureDelay, 4)
        XCTAssertEqual(rec.plannedDeparture.timeIntervalSince1970, 1_796_103_900)
        XCTAssertEqual(TimeFmt.hm(rec.ts), "07:00")
        XCTAssertEqual(rec.cid, "703@1796103900")
    }

    func testLastRecordWinsAndTransferOk() {
        let text = [
            line(0, ts: s2Dep - 1800, dd: 0, ad: 0),
            line(1, ts: s2Dep - 1800, dd: 0, ad: 0),
            line(0, ts: s2Dep - 300, dd: 1, ad: 2)
        ].joined(separator: "\n")
        let trips = TripBuilder.build(records: LogParser.parse(text: text).records)
        XCTAssertEqual(trips.count, 1)
        let t = trips[0]
        XCTAssertTrue(t.isComplete)
        XCTAssertEqual(t.legs[0].samples, 2)
        XCTAssertEqual(t.legs[0].arrivalDelay, 2)
        XCTAssertEqual(t.transfers.count, 1)
        // geplant: 11 - 7 = 4 min, minus 2 Fußweg = 2; ist: 2 - 2 = 0 → knapp
        XCTAssertEqual(t.transfers[0].plannedBuffer, 2)
        XCTAssertEqual(t.transfers[0].realBuffer, 0)
        XCTAssertEqual(t.transfers[0].status, .knapp)
        XCTAssertEqual(t.patternKey, "07:12 S2 → 704")
    }

    func testMissedTransferUsesReplacement() {
        let nextBusDep = busDep + 20 * 60
        let replacement = #"{"v":1,"ts":\#(nextBusDep - 300),"dir":"hin","cid":"704@\#(nextBusDep)","leg":0,"legs":1,"line":"704","from":"Röhrmoos","to":"Weichs, Realschule","dp":\#(nextBusDep),"dd":1,"ap":\#(nextBusDep + 840),"ad":1,"cx":0,"walk":0}"#
        let text = [
            line(0, ts: s2Dep, dd: 5, ad: 5),
            line(1, ts: s2Dep, dd: 0, ad: 0),
            replacement
        ].joined(separator: "\n")
        let trips = TripBuilder.build(records: LogParser.parse(text: text).records)
        let t = try! XCTUnwrap(trips.first { $0.legs.count == 2 })
        XCTAssertEqual(t.transfers[0].realBuffer, -3)
        XCTAssertEqual(t.transfers[0].status, .verpasst)
        XCTAssertTrue(t.missedTransfer)
        XCTAssertEqual(t.replacementLine, "704")
        // Ankunft 21 min später als geplant (20 min Takt + 1 min Verspätung)
        XCTAssertEqual(t.passengerDelay, 21)

        var settings = AnalysisSettings()
        settings.schoolArrivalDeadline = 7 * 60 + 50
        let s = Stats.summary(trips.filter { $0.legs.count == 2 }, settings: settings)
        XCTAssertEqual(s.transfersMissed, 1)
        XCTAssertEqual(s.punctual, 0)
        XCTAssertEqual(s.lateForSchool, 1)
    }

    func testCancelledTripCounted() {
        let text = [line(0, ts: s2Dep, dd: nil, ad: nil, cx: 1), line(1, ts: s2Dep, dd: 0, ad: 0)].joined(separator: "\n")
        let trips = TripBuilder.build(records: LogParser.parse(text: text).records)
        let s = Stats.summary(trips)
        XCTAssertEqual(s.cancelled, 1)
        XCTAssertEqual(s.measured, 0)
        XCTAssertEqual(trips[0].transfers[0].status, .unbekannt)
    }

    func testQuantile() {
        XCTAssertEqual(Stats.quantile([1, 2, 3, 4], 0.5), 2.5)
        XCTAssertEqual(Stats.quantile([5], 0.9), 5)
        XCTAssertNil(Stats.quantile([], 0.5))
    }

    func testMergeDeduplicates() {
        let p = LogParser.parse(text: line(0, ts: s2Dep, dd: 1, ad: 1))
        var h = HistoryFile()
        XCTAssertEqual(HistoryStore.merge(p, into: &h).records, 1)
        XCTAssertEqual(HistoryStore.merge(p, into: &h).records, 0)
        XCTAssertEqual(h.records.count, 1)
    }

    func testHistoryRoundTrip() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("schulweg-test-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = HistoryStore(url: url)
        var h = HistoryFile()
        HistoryStore.merge(LogParser.parse(text: line(0, ts: s2Dep, dd: 1, ad: 1)), into: &h)
        try store.save(h)
        let loaded = try store.load()
        XCTAssertEqual(loaded.records, h.records)
    }

    func testCSVEscaping() {
        let csv = CSVExporter.encode([["a;b", "c\"d", "e"]])
        XCTAssertEqual(csv, "\"a;b\";\"c\"\"d\";e\r\n")
    }

    func testOTAMultipart() {
        let body = OTAUploader.multipartBody(firmware: Data([0xE9, 1, 2]), fileName: "firmware.bin", boundary: "XYZ")
        let s = String(decoding: body, as: UTF8.self)
        XCTAssertTrue(s.hasPrefix("--XYZ\r\nContent-Disposition: form-data; name=\"firmware\"; filename=\"firmware.bin\""))
        XCTAssertTrue(s.hasSuffix("\r\n--XYZ--\r\n"))
    }

    func testSampleLogParses() throws {
        // Beispieldaten aus dem Repo
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Beispieldaten/beispiel-log.jsonl")
        let r = LogParser.parse(data: try Data(contentsOf: url))
        XCTAssertGreaterThan(r.records.count, 500)
        XCTAssertTrue(r.errors.isEmpty, r.errors.joined(separator: "\n"))
        let trips = TripBuilder.build(records: r.records)
        XCTAssertGreaterThan(trips.count, 100)
        let s = Stats.summary(trips)
        XCTAssertNotNil(s.punctuality)
        XCTAssertGreaterThan(s.transfers, 0)
    }
}
