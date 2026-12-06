import SwiftUI
import AppKit
import UniformTypeIdentifiers
import SchulwegCore

/// Dialog „NodeMCU programmieren“.
struct FlasherView: View {
    @EnvironmentObject var model: AppModel
    @StateObject private var flasher = Flasher()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("NodeMCU programmieren").font(.title2.bold())
            Picker("Methode", selection: $flasher.method) {
                ForEach(Flasher.Method.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            Text(explanation).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)

            Form {
                if flasher.method != .esptool {
                    HStack {
                        TextField("Firmware-Ordner (firmware/ im Repo)", text: $flasher.firmwareDir)
                        Button("Wählen …") { chooseFolder() }
                        Image(systemName: flasher.firmwareDirValid ? "checkmark.circle.fill" : "questionmark.circle")
                            .foregroundStyle(flasher.firmwareDirValid ? .green : .secondary)
                            .help(flasher.firmwareDirValid ? "platformio.ini gefunden" : "Ordner mit platformio.ini wählen")
                    }
                }
                if flasher.method != .platformio {
                    HStack {
                        TextField("Firmware-Datei (.bin)", text: $flasher.binPath, prompt: Text(flasher.defaultBin.isEmpty ? "firmware.bin wählen" : flasher.defaultBin))
                        Button("Wählen …") { chooseBin() }
                    }
                }
                if flasher.method != .ota {
                    HStack {
                        Picker("USB-Port", selection: $flasher.port) {
                            if flasher.ports.isEmpty { Text("kein NodeMCU gefunden").tag("") }
                            ForEach(flasher.ports, id: \.self) { Text($0).tag($0) }
                        }
                        Button("Ports suchen") { flasher.refreshPorts() }
                    }
                } else {
                    LabeledContent("Gerät", value: model.deviceAddress)
                    Toggle("Vorher mit PlatformIO neu bauen", isOn: $flasher.buildBeforeOTA)
                        .disabled(!flasher.firmwareDirValid)
                }
                if flasher.method == .platformio || (flasher.method == .ota && flasher.buildBeforeOTA) {
                    TextField("WLAN-Name (SSID)", text: $flasher.wifiSSID, prompt: Text("leer = secrets.h verwenden"))
                    SecureField("WLAN-Passwort", text: $flasher.wifiPassword, prompt: Text("wird nicht gespeichert"))
                }
                HStack {
                    TextField("OTA-Benutzer", text: $flasher.otaUser)
                    SecureField("OTA-Passwort", text: $flasher.otaPassword)
                }
            }

            ScrollViewReader { proxy in
                ScrollView {
                    Text(flasher.log.isEmpty ? "Ausgabe erscheint hier." : flasher.log)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(flasher.log.isEmpty ? .secondary : .primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                        .padding(8)
                    Color.clear.frame(height: 1).id("end")
                }
                .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .textBackgroundColor)))
                .onChange(of: flasher.log) { _, _ in proxy.scrollTo("end", anchor: .bottom) }
            }
            .frame(minHeight: 180)

            HStack {
                if let ok = flasher.lastResult {
                    Label(ok ? "Erfolgreich programmiert" : "Fehlgeschlagen",
                          systemImage: ok ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(ok ? .green : .red)
                }
                Spacer()
                if flasher.running {
                    ProgressView().controlSize(.small)
                    Button("Abbrechen") { flasher.cancel() }
                }
                Button("Schließen") { dismiss() }.disabled(flasher.running)
                Button("Programmieren") { flasher.start(deviceAddress: model.deviceAddress) }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(flasher.running)
            }
        }
        .padding(20)
        .frame(width: 680, height: 640)
        .onAppear { if flasher.firmwareDir.isEmpty { flasher.firmwareDir = Self.guessFirmwareDir() ?? "" } }
    }

    private var explanation: String {
        switch flasher.method {
        case .platformio:
            return "Baut die Firmware aus dem Ordner firmware/ (PlatformIO, Umgebung nodemcuv2) und lädt sie per USB auf den NodeMCU. WLAN-Daten werden als Build-Flags übergeben; leer lassen, wenn secrets.h gepflegt ist. Voraussetzung: brew install platformio."
        case .esptool:
            return "Schreibt eine fertige firmware.bin per USB an Adresse 0x0 (esptool, 921600 Baud mit Rückfall auf 115200). Voraussetzung: brew install esptool oder eine PlatformIO-Installation."
        case .ota:
            return "Lädt die Firmware per WLAN an http://\(model.deviceAddress)/update hoch (kein USB-Kabel nötig). Funktioniert, sobald einmal eine Firmware mit OTA per USB aufgespielt ist."
        }
    }

    private func chooseFolder() {
        let p = NSOpenPanel()
        p.canChooseDirectories = true
        p.canChooseFiles = false
        p.message = "Ordner firmware/ im Repo Schulweg-Weichs wählen (enthält platformio.ini)"
        if p.runModal() == .OK, let u = p.url { flasher.firmwareDir = u.path }
    }

    private func chooseBin() {
        let p = NSOpenPanel()
        p.canChooseFiles = true
        p.allowedContentTypes = [UTType(filenameExtension: "bin") ?? .data]
        if p.runModal() == .OK, let u = p.url { flasher.binPath = u.path }
    }

    /// Wenn die App aus dem Repo gestartet wird (swift run in macos-app/), liegt firmware/ daneben.
    static func guessFirmwareDir() -> String? {
        var candidates = [FileManager.default.currentDirectoryPath]
        candidates.append(Bundle.main.bundleURL.deletingLastPathComponent().path)
        for start in candidates {
            var url = URL(fileURLWithPath: start)
            for _ in 0..<5 {
                let fw = url.appendingPathComponent("firmware")
                if FileManager.default.fileExists(atPath: fw.appendingPathComponent("platformio.ini").path) { return fw.path }
                url.deleteLastPathComponent()
            }
        }
        return nil
    }
}
