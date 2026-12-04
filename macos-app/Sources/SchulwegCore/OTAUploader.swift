import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Firmware-Update per WLAN über ESP8266HTTPUpdateServer (POST /update, multipart, Feld "firmware").
public struct OTAUploader: Sendable {
    public let baseURL: URL
    public var user: String
    public var password: String

    public init(address: String, user: String = "admin", password: String = "schulweg") throws {
        baseURL = try DeviceClient(address: address).baseURL
        self.user = user
        self.password = password
    }

    /// Baut den Multipart-Body; öffentlich für Tests.
    public static func multipartBody(firmware: Data, fileName: String, boundary: String) -> Data {
        var body = Data()
        body.append(Data("--\(boundary)\r\n".utf8))
        body.append(Data("Content-Disposition: form-data; name=\"firmware\"; filename=\"\(fileName)\"\r\n".utf8))
        body.append(Data("Content-Type: application/octet-stream\r\n\r\n".utf8))
        body.append(firmware)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        return body
    }

    /// Lädt die Firmware hoch. Gibt die Antwort des Geräts zurück.
    public func upload(firmware: URL) async throws -> String {
        let data = try Data(contentsOf: firmware)
        guard data.count > 1024, data.first == 0xE9 else {
            throw DeviceError.badAddress("\(firmware.lastPathComponent) ist keine ESP8266-Firmware (.bin)")
        }
        let boundary = "SchulwegBoundary\(UUID().uuidString)"
        var req = URLRequest(url: baseURL.appendingPathComponent("update"), timeoutInterval: 120)
        req.httpMethod = "POST"
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        let auth = Data("\(user):\(password)".utf8).base64EncodedString()
        req.setValue("Basic \(auth)", forHTTPHeaderField: "Authorization")
        let body = Self.multipartBody(firmware: data, fileName: firmware.lastPathComponent, boundary: boundary)
        let (respData, resp) = try await URLSession.shared.upload(for: req, from: body)
        let text = String(decoding: respData, as: UTF8.self)
        if let h = resp as? HTTPURLResponse, !(200..<300).contains(h.statusCode) {
            if h.statusCode == 401 { throw DeviceError.http(401, "/update (Benutzer/Passwort falsch)") }
            throw DeviceError.http(h.statusCode, "/update")
        }
        if text.lowercased().contains("fail") { throw DeviceError.http(500, "/update: \(text)") }
        return text
    }
}
