import Foundation

/// Lokale Historie aller jemals eingelesenen Messungen
/// (~/Library/Application Support/SchulwegAnalyse/historie.json).
/// Das Log auf dem NodeMCU darf also gelöscht werden, ohne dass Daten verloren gehen.
public struct HistoryFile: Codable, Sendable {
    public var version = 1
    public var records: [LogRecord] = []
    public var events: [DeviceEvent] = []
    public var lastFetch: Date?

    public init() {}
}

public final class HistoryStore: @unchecked Sendable {
    public let url: URL

    public init(url: URL? = nil) {
        if let url {
            self.url = url
        } else {
            let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
            self.url = base.appendingPathComponent("SchulwegAnalyse", isDirectory: true)
                .appendingPathComponent("historie.json")
        }
    }

    private var encoder: JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .secondsSince1970
        e.outputFormatting = [.sortedKeys]
        return e
    }

    private var decoder: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .secondsSince1970
        return d
    }

    public func load() throws -> HistoryFile {
        guard FileManager.default.fileExists(atPath: url.path) else { return HistoryFile() }
        return try decoder.decode(HistoryFile.self, from: Data(contentsOf: url))
    }

    public func save(_ file: HistoryFile) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(file).write(to: url, options: .atomic)
    }

    /// Fügt neue Messungen hinzu (Duplikate werden ignoriert). Gibt die Anzahl neuer Messungen zurück.
    @discardableResult
    public static func merge(_ parsed: ParseResult, into file: inout HistoryFile) -> (records: Int, events: Int) {
        var keys = Set(file.records.map(\.recordKey))
        var added = 0
        for r in parsed.records where keys.insert(r.recordKey).inserted {
            file.records.append(r); added += 1
        }
        var evKeys = Set(file.events.map(\.id))
        var addedEv = 0
        for e in parsed.events where evKeys.insert(e.id).inserted {
            file.events.append(e); addedEv += 1
        }
        file.records.sort { $0.ts < $1.ts }
        file.events.sort { $0.ts < $1.ts }
        return (added, addedEv)
    }
}
