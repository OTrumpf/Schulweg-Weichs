import Foundation
import SwiftUI
import AppKit
import UniformTypeIdentifiers
import SchulwegCore

enum DateRange: String, CaseIterable, Identifiable {
    case all, last7, last30, last90, schoolYear
    var id: String { rawValue }
    var label: String {
        switch self {
        case .all: return "Gesamter Zeitraum"
        case .last7: return "Letzte 7 Tage"
        case .last30: return "Letzte 30 Tage"
        case .last90: return "Letzte 90 Tage"
        case .schoolYear: return "Aktuelles Schuljahr"
        }
    }

    func contains(_ day: Date, now: Date = Date()) -> Bool {
        let cal = TimeFmt.calendar
        switch self {
        case .all: return true
        case .last7: return day >= cal.date(byAdding: .day, value: -7, to: now)!
        case .last30: return day >= cal.date(byAdding: .day, value: -30, to: now)!
        case .last90: return day >= cal.date(byAdding: .day, value: -90, to: now)!
        case .schoolYear:
            // Schuljahr in Bayern beginnt im September
            let y = cal.component(.year, from: now)
            let m = cal.component(.month, from: now)
            let startYear = m >= 9 ? y : y - 1
            let start = cal.date(from: DateComponents(year: startYear, month: 9, day: 1))!
            return day >= start
        }
    }
}

enum DirectionFilter: String, CaseIterable, Identifiable {
    case beide, hin, rueck
    var id: String { rawValue }
    var label: String {
        switch self {
        case .beide: return "Beide Richtungen"
        case .hin: return "Hinfahrt"
        case .rueck: return "Rückfahrt"
        }
    }
    func matches(_ d: Direction) -> Bool {
        switch self {
        case .beide: return true
        case .hin: return d == .hin
        case .rueck: return d == .rueck
        }
    }
}

@MainActor
final class AppModel: ObservableObject {
    // Daten
    @Published private(set) var history = HistoryFile()
    @Published private(set) var allTrips: [Trip] = []

    // Filter
    @Published var directionFilter: DirectionFilter = .beide
    @Published var range: DateRange = .all
    @Published var weekdaysOnly = true

    // Einstellungen
    @Published var settings: AnalysisSettings {
        didSet { saveSettings(); rebuild() }
    }
    @Published var deviceAddress: String = UserDefaults.standard.string(forKey: "deviceAddress") ?? "schulweg.local" {
        didSet { UserDefaults.standard.set(deviceAddress, forKey: "deviceAddress") }
    }

    // Gerät
    @Published var deviceStatus: [(key: String, value: String)] = []
    @Published var isBusy = false
    @Published var message: String?
    @Published var errorMessage: String?

    private let store = HistoryStore()

    init() {
        if let data = UserDefaults.standard.data(forKey: "analysisSettings"),
           let s = try? JSONDecoder().decode(AnalysisSettings.self, from: data) {
            settings = s
        } else {
            settings = AnalysisSettings()
        }
        do {
            history = try store.load()
        } catch {
            errorMessage = "Historie konnte nicht geladen werden: \(error.localizedDescription)"
        }
        rebuild()
    }

    var storeURL: URL { store.url }

    var trips: [Trip] {
        allTrips.filter { t in
            directionFilter.matches(t.dir)
                && range.contains(t.serviceDay)
                && (!weekdaysOnly || TimeFmt.weekdayIndex(t.serviceDay) <= 5)
        }
    }

    var summary: Summary { Stats.summary(trips, settings: settings) }

    func summary(for dir: Direction) -> Summary {
        Stats.summary(trips.filter { $0.dir == dir }, settings: settings)
    }

    // MARK: - Daten einlesen

    private func rebuild() {
        allTrips = TripBuilder.build(records: history.records, settings: settings)
    }

    private func saveSettings() {
        if let d = try? JSONEncoder().encode(settings) { UserDefaults.standard.set(d, forKey: "analysisSettings") }
    }

    private func ingest(_ data: Data, source: String) {
        let parsed = LogParser.parse(data: data)
        var h = history
        let added = HistoryStore.merge(parsed, into: &h)
        if source == "Gerät" { h.lastFetch = Date() }
        do {
            try store.save(h)
        } catch {
            errorMessage = "Historie konnte nicht gespeichert werden: \(error.localizedDescription)"
        }
        history = h
        rebuild()
        var text = "\(source): \(parsed.records.count) Messungen gelesen, \(added.records) neu"
        if added.events > 0 { text += ", \(added.events) Ereignisse" }
        if parsed.skipped > 0 { text += ", \(parsed.skipped) Zeilen übersprungen" }
        message = text + "."
        if !parsed.errors.isEmpty && parsed.records.isEmpty {
            errorMessage = "Keine Messungen erkannt. " + parsed.errors.prefix(3).joined(separator: "; ")
        }
    }

    func importFiles(_ urls: [URL]) {
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            do {
                ingest(try Data(contentsOf: url), source: url.lastPathComponent)
            } catch {
                errorMessage = "\(url.lastPathComponent) konnte nicht gelesen werden: \(error.localizedDescription)"
            }
        }
    }

    func fetchFromDevice(full: Bool = false) async {
        await runOnDevice { client in
            let since = full ? nil : self.history.records.last?.ts.addingTimeInterval(-3600)
            let data = try await client.fetchLog(since: since)
            self.ingest(data, source: "Gerät")
            self.deviceStatus = (try? await client.fetchStatus()) ?? self.deviceStatus
        }
    }

    func refreshStatus() async {
        await runOnDevice { client in
            self.deviceStatus = try await client.fetchStatus()
            self.message = "Gerät erreichbar."
        }
    }

    func clearDevice() async {
        await runOnDevice { client in
            // Sicherheitshalber vorher alles abholen
            let data = try await client.fetchLog()
            self.ingest(data, source: "Gerät")
            try await client.clear()
            self.message = "Log auf dem Gerät gelöscht (vorher \(self.history.records.count) Messungen lokal gesichert)."
            self.deviceStatus = (try? await client.fetchStatus()) ?? []
        }
    }

    private func runOnDevice(_ work: (DeviceClient) async throws -> Void) async {
        errorMessage = nil
        isBusy = true
        defer { isBusy = false }
        do {
            let client = try DeviceClient(address: deviceAddress)
            try await work(client)
        } catch {
            errorMessage = "Gerät \(deviceAddress): \(error.localizedDescription)"
        }
    }

    func deleteHistory() {
        history = HistoryFile()
        try? store.save(history)
        rebuild()
        message = "Lokale Historie gelöscht."
    }

    // MARK: - Export

    func exportCSV(_ kind: ExportKind) {
        let csv: String
        switch kind {
        case .trips: csv = CSVExporter.trips(trips)
        case .transfers: csv = CSVExporter.transfers(trips)
        case .legs: csv = CSVExporter.legs(trips)
        }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = "schulweg-\(kind.fileSuffix)-\(TimeFmt.isoDay(Date())).csv"
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try CSVExporter.data(csv).write(to: url, options: .atomic)
            message = "Exportiert: \(url.lastPathComponent)"
        } catch {
            errorMessage = "Export fehlgeschlagen: \(error.localizedDescription)"
        }
    }

    func exportRawLog() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "schulweg-log-\(TimeFmt.isoDay(Date())).jsonl"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let lines = history.records.map { r -> String in
            var o: [String: Any] = [
                "v": 1, "ts": Int(r.ts.timeIntervalSince1970), "dir": r.dir.rawValue, "cid": r.cid,
                "leg": r.leg, "line": r.line, "from": r.from, "to": r.to,
                "dp": Int(r.plannedDeparture.timeIntervalSince1970), "cx": r.cancelled ? 1 : 0, "walk": r.walk
            ]
            if let v = r.legs { o["legs"] = v }
            if let v = r.type { o["type"] = v }
            if let v = r.dest { o["dest"] = v }
            if let v = r.departureDelay { o["dd"] = v }
            if let v = r.plannedArrival { o["ap"] = Int(v.timeIntervalSince1970) }
            if let v = r.arrivalDelay { o["ad"] = v }
            if let v = r.realtime { o["rt"] = v ? 1 : 0 }
            if let v = r.platform { o["pl"] = v }
            let d = (try? JSONSerialization.data(withJSONObject: o, options: [.sortedKeys])) ?? Data()
            return String(decoding: d, as: UTF8.self)
        }
        do {
            try (lines.joined(separator: "\n") + "\n").write(to: url, atomically: true, encoding: .utf8)
            message = "Rohdaten exportiert: \(url.lastPathComponent)"
        } catch {
            errorMessage = "Export fehlgeschlagen: \(error.localizedDescription)"
        }
    }
}

enum ExportKind: String, CaseIterable, Identifiable {
    case trips, transfers, legs
    var id: String { rawValue }
    var label: String {
        switch self {
        case .trips: return "Verbindungen als CSV …"
        case .transfers: return "Umstiege als CSV …"
        case .legs: return "Teilstücke als CSV …"
        }
    }
    var fileSuffix: String {
        switch self {
        case .trips: return "verbindungen"
        case .transfers: return "umstiege"
        case .legs: return "teilstuecke"
        }
    }
}
