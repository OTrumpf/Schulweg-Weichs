import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum DeviceError: LocalizedError {
    case badAddress(String)
    case http(Int, String)

    public var errorDescription: String? {
        switch self {
        case .badAddress(let s): return "Ungültige Adresse: \(s)"
        case .http(let code, let path): return "Gerät antwortet mit HTTP \(code) auf \(path)"
        }
    }
}

/// HTTP-Zugriff auf den NodeMCU (GET /log, GET /status, POST /clear).
public struct DeviceClient: Sendable {
    public let baseURL: URL
    public var timeout: TimeInterval = 20

    /// `address` darf "schulweg.local", "192.168.178.50", "192.168.178.50:8080" oder eine volle URL sein.
    public init(address: String) throws {
        var a = address.trimmingCharacters(in: .whitespacesAndNewlines)
        while a.hasSuffix("/") { a.removeLast() }
        if !a.lowercased().hasPrefix("http://") && !a.lowercased().hasPrefix("https://") { a = "http://" + a }
        guard let url = URL(string: a), url.host != nil else { throw DeviceError.badAddress(address) }
        baseURL = url
    }

    private func request(_ path: String, method: String = "GET", query: [URLQueryItem] = []) throws -> URLRequest {
        guard var comps = URLComponents(url: baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false) else {
            throw DeviceError.badAddress(baseURL.absoluteString)
        }
        if !query.isEmpty { comps.queryItems = query }
        guard let url = comps.url else { throw DeviceError.badAddress(baseURL.absoluteString) }
        var r = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
        r.httpMethod = method
        return r
    }

    private func send(_ req: URLRequest) async throws -> Data {
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let h = resp as? HTTPURLResponse, !(200..<300).contains(h.statusCode) {
            throw DeviceError.http(h.statusCode, req.url?.path ?? "")
        }
        return data
    }

    /// Lädt das Log; mit `since` nur neuere Zeilen (falls die Firmware das unterstützt).
    public func fetchLog(since: Date? = nil) async throws -> Data {
        var q: [URLQueryItem] = []
        if let since { q.append(URLQueryItem(name: "since", value: String(Int(since.timeIntervalSince1970)))) }
        var req = try request("log", query: q)
        req.timeoutInterval = max(timeout, 60)
        return try await send(req)
    }

    /// Status als sortierte Schlüssel/Wert-Liste (Format absichtlich offen).
    public func fetchStatus() async throws -> [(key: String, value: String)] {
        let data = try await send(try request("status"))
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return [("Antwort", String(decoding: data, as: UTF8.self))]
        }
        return obj.keys.sorted().map { k in (k, Self.describe(obj[k])) }
    }

    /// Löscht das Log auf dem Gerät.
    public func clear() async throws {
        _ = try await send(try request("clear", method: "POST"))
    }

    static func describe(_ v: Any?) -> String {
        switch v {
        case let s as String: return s
        case let n as NSNumber: return n.stringValue
        case nil, is NSNull: return "–"
        default:
            if let v, let d = try? JSONSerialization.data(withJSONObject: v), let s = String(data: d, encoding: .utf8) { return s }
            return "\(v!)"
        }
    }
}
