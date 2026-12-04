import SwiftUI
import AppKit
import UniformTypeIdentifiers

@main
struct SchulwegAnalyseApp: App {
    @StateObject private var model = AppModel()

    init() {
        // Beim Start per `swift run` (ohne .app-Bundle) als normale App mit Dock-Symbol erscheinen.
        NSApplication.shared.setActivationPolicy(.regular)
        DispatchQueue.main.async { NSApplication.shared.activate(ignoringOtherApps: true) }
    }

    var body: some Scene {
        WindowGroup("Schulweg Weichs – Pünktlichkeit") {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 1000, minHeight: 650)
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Logdatei importieren …") { ImportPanel.run(model: model) }
                    .keyboardShortcut("o")
                Button("Vom Gerät abrufen") { Task { await model.fetchFromDevice() } }
                    .keyboardShortcut("r")
            }
            CommandGroup(after: .importExport) {
                Menu("Exportieren") {
                    ForEach(ExportKind.allCases) { k in
                        Button(k.label) { model.exportCSV(k) }
                    }
                    Divider()
                    Button("Rohdaten (JSON Lines) …") { model.exportRawLog() }
                }
            }
        }

        Settings {
            SettingsView()
                .environmentObject(model)
        }
    }
}

enum ImportPanel {
    @MainActor
    static func run(model: AppModel) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.json, .plainText, .commaSeparatedText, .data]
        panel.message = "Logdatei(en) des NodeMCU auswählen (JSON Lines, z.B. log.jsonl)"
        if panel.runModal() == .OK { model.importFiles(panel.urls) }
    }
}
