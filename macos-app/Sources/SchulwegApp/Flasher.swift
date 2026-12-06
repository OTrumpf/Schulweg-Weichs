import Foundation
import SchulwegCore

/// Programmiert den NodeMCU: per USB (PlatformIO oder esptool) oder per WLAN (OTA).
@MainActor
final class Flasher: ObservableObject {
    enum Method: String, CaseIterable, Identifiable {
        case platformio, esptool, ota
        var id: String { rawValue }
        var label: String {
            switch self {
            case .platformio: return "Bauen + USB (PlatformIO)"
            case .esptool: return "Fertige .bin per USB"
            case .ota: return "Per WLAN (OTA)"
            }
        }
    }

    @Published var method: Method = .platformio
    @Published var firmwareDir: String = UserDefaults.standard.string(forKey: "firmwareDir") ?? "" {
        didSet { UserDefaults.standard.set(firmwareDir, forKey: "firmwareDir") }
    }
    @Published var binPath: String = UserDefaults.standard.string(forKey: "firmwareBin") ?? "" {
        didSet { UserDefaults.standard.set(binPath, forKey: "firmwareBin") }
    }
    @Published var wifiSSID: String = UserDefaults.standard.string(forKey: "wifiSSID") ?? "" {
        didSet { UserDefaults.standard.set(wifiSSID, forKey: "wifiSSID") }
    }
    /// Wird absichtlich nicht gespeichert.
    @Published var wifiPassword = ""
    @Published var otaUser = "admin"
    @Published var otaPassword = "schulweg"
    @Published var ports: [String] = []
    @Published var port: String = ""
    @Published var buildBeforeOTA = true
    @Published private(set) var log = ""
    @Published private(set) var running = false
    @Published private(set) var lastResult: Bool?

    private var process: Process?

    static let env = "nodemcuv2"

    init() { refreshPorts() }

    // MARK: - Ports und Werkzeuge

    func refreshPorts() {
        let items = (try? FileManager.default.contentsOfDirectory(atPath: "/dev")) ?? []
        let prefixes = ["cu.usbserial", "cu.wchusbserial", "cu.SLAB_USBtoUART", "cu.usbmodem"]
        ports = items.filter { n in prefixes.contains { n.hasPrefix($0) } }.sorted().map { "/dev/" + $0 }
        if !ports.contains(port) { port = ports.first ?? "" }
    }

    private static let home = FileManager.default.homeDirectoryForCurrentUser.path
    private static let extraPath = ["\(home)/.platformio/penv/bin", "/opt/homebrew/bin", "/usr/local/bin",
                                    "\(home)/.local/bin", "/usr/bin", "/bin"]

    private static func find(_ names: [String]) -> String? {
        for dir in extraPath {
            for n in names {
                let p = "\(dir)/\(n)"
                if FileManager.default.isExecutableFile(atPath: p) { return p }
            }
        }
        return nil
    }

    var defaultBin: String {
        firmwareDir.isEmpty ? "" : (firmwareDir as NSString).appendingPathComponent(".pio/build/\(Self.env)/firmware.bin")
    }

    var effectiveBin: String { binPath.isEmpty ? defaultBin : binPath }

    var firmwareDirValid: Bool {
        FileManager.default.fileExists(atPath: (firmwareDir as NSString).appendingPathComponent("platformio.ini"))
    }

    // MARK: - Ablauf

    func start(deviceAddress: String) {
        guard !running else { return }
        log = ""
        lastResult = nil
        running = true
        Task {
            let ok: Bool
            switch method {
            case .platformio: ok = await runPlatformIO(upload: true)
            case .esptool: ok = await runEsptool()
            case .ota:
                var built = true
                if buildBeforeOTA && firmwareDirValid { built = await runPlatformIO(upload: false) }
                ok = built ? await runOTA(address: deviceAddress) : false
            }
            lastResult = ok
            running = false
            append(ok ? "\n✅ Fertig. Der NodeMCU startet neu." : "\n❌ Abgebrochen – Meldungen oben prüfen.")
        }
    }

    func cancel() {
        process?.terminate()
        append("\nAbbruch angefordert …")
    }

    private func append(_ s: String) {
        log += s.hasSuffix("\n") ? s : s + "\n"
    }

    private func runPlatformIO(upload: Bool) async -> Bool {
        guard firmwareDirValid else {
            append("Firmware-Ordner mit platformio.ini auswählen (im Repo: firmware/)."); return false
        }
        guard let pio = Self.find(["pio", "platformio"]) else {
            append("PlatformIO nicht gefunden. Installation: brew install platformio"); return false
        }
        var args = ["run", "-e", Self.env]
        if upload {
            guard !port.isEmpty else { append("Kein USB-Port gefunden. NodeMCU per USB anschließen und „Ports suchen“ drücken."); return false }
            args += ["-t", "upload", "--upload-port", port]
        }
        var env: [String: String] = [:]
        var flags: [String] = []
        if !wifiSSID.isEmpty { flags.append(Self.define("WIFI_SSID", wifiSSID)) }
        if !wifiPassword.isEmpty { flags.append(Self.define("WIFI_PASS", wifiPassword)) }
        if !otaUser.isEmpty { flags.append(Self.define("OTA_USER", otaUser)) }
        if !otaPassword.isEmpty { flags.append(Self.define("OTA_PASS", otaPassword)) }
        if !flags.isEmpty { env["PLATFORMIO_BUILD_FLAGS"] = flags.joined(separator: " ") }
        append("$ pio \(args.joined(separator: " "))" + (flags.isEmpty ? "" : "  (WLAN-/OTA-Daten als Build-Flags)"))
        return await run(pio, args, cwd: firmwareDir, env: env)
    }

    /// Baut ein Build-Flag mit String-Literal, z.B. '-DWIFI_SSID="Mein WLAN"'.
    /// PlatformIO zerlegt PLATFORMIO_BUILD_FLAGS wie eine Shell, daher in einfache Anführungszeichen.
    static func define(_ name: String, _ value: String) -> String {
        let c = value.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        let flag = "-D\(name)=\"\(c)\""
        return "'" + flag.replacingOccurrences(of: "'", with: "'\"'\"'") + "'"
    }

    private func runEsptool() async -> Bool {
        let bin = effectiveBin
        guard FileManager.default.fileExists(atPath: bin) else {
            append("Firmware-Datei nicht gefunden: \(bin.isEmpty ? "(keine gewählt)" : bin)"); return false
        }
        guard !port.isEmpty else { append("Kein USB-Port gefunden. NodeMCU per USB anschließen."); return false }
        var exe: String
        var pre: [String] = []
        if let e = Self.find(["esptool.py", "esptool"]) {
            exe = e
        } else {
            let bundled = "\(Self.home)/.platformio/packages/tool-esptoolpy/esptool.py"
            guard FileManager.default.fileExists(atPath: bundled), let py = Self.find(["python3"]) else {
                append("esptool nicht gefunden. Installation: brew install esptool (oder pip3 install esptool)"); return false
            }
            exe = py; pre = [bundled]
        }
        for baud in ["921600", "115200"] {
            let args = pre + ["--chip", "esp8266", "--port", port, "--baud", baud, "write_flash", "0x0", bin]
            append("$ esptool \(args.dropFirst(pre.count).joined(separator: " "))")
            if await run(exe, args, cwd: nil, env: [:]) { return true }
            if baud == "921600" { append("Erneuter Versuch mit 115200 Baud …") }
        }
        return false
    }

    private func runOTA(address: String) async -> Bool {
        let bin = effectiveBin
        guard FileManager.default.fileExists(atPath: bin) else {
            append("Firmware-Datei nicht gefunden: \(bin.isEmpty ? "(keine gewählt)" : bin)"); return false
        }
        do {
            let up = try OTAUploader(address: address, user: otaUser, password: otaPassword)
            append("Lade \((bin as NSString).lastPathComponent) per WLAN an \(up.baseURL.absoluteString)/update …")
            let answer = try await up.upload(firmware: URL(fileURLWithPath: bin))
            append("Antwort: \(answer.trimmingCharacters(in: .whitespacesAndNewlines))")
            return true
        } catch {
            append("OTA fehlgeschlagen: \(error.localizedDescription)")
            return false
        }
    }

    private func run(_ exe: String, _ args: [String], cwd: String?, env extra: [String: String]) async -> Bool {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: exe)
        p.arguments = args
        if let cwd { p.currentDirectoryURL = URL(fileURLWithPath: cwd) }
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = (Self.extraPath + [env["PATH"] ?? ""]).joined(separator: ":")
        env["PYTHONUNBUFFERED"] = "1"
        for (k, v) in extra { env[k] = v }
        p.environment = env
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        pipe.fileHandleForReading.readabilityHandler = { [weak self] h in
            let d = h.availableData
            guard !d.isEmpty else { return }
            let s = String(decoding: d, as: UTF8.self)
            Task { @MainActor in self?.log += s }
        }
        process = p
        return await withCheckedContinuation { (cont: CheckedContinuation<Bool, Never>) in
            p.terminationHandler = { proc in
                pipe.fileHandleForReading.readabilityHandler = nil
                cont.resume(returning: proc.terminationStatus == 0)
            }
            do {
                try p.run()
            } catch {
                pipe.fileHandleForReading.readabilityHandler = nil
                Task { @MainActor in self.append("Start fehlgeschlagen: \(error.localizedDescription)") }
                cont.resume(returning: false)
            }
        }
    }
}
