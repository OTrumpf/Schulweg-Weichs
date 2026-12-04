import SwiftUI
import AppKit
import SchulwegCore

/// Gerät finden, Log abrufen, Gerät programmieren, Historie verwalten.
struct DeviceView: View {
    @EnvironmentObject var model: AppModel
    @StateObject private var bonjour = BonjourBrowser()
    @State private var confirmClear = false
    @State private var confirmDelete = false
    @State private var showFlasher = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Card(title: "NodeMCU im WLAN", subtitle: "Adresse als schulweg.local oder IP, z.B. 192.168.178.50") {
                    HStack {
                        TextField("Adresse", text: $model.deviceAddress).textFieldStyle(.roundedBorder).frame(maxWidth: 320)
                        Button("Status prüfen") { Task { await model.refreshStatus() } }
                        Button("Neue Daten abrufen") { Task { await model.fetchFromDevice() } }
                            .buttonStyle(.borderedProminent)
                        Button("Alles neu abrufen") { Task { await model.fetchFromDevice(full: true) } }
                        if model.isBusy { ProgressView().controlSize(.small) }
                    }
                    HStack(spacing: 8) {
                        Text("Gefunden per Bonjour:").foregroundStyle(.secondary)
                        if bonjour.devices.isEmpty {
                            Text(bonjour.isSearching ? "suche …" : "nichts").foregroundStyle(.secondary)
                        }
                        ForEach(bonjour.devices) { d in
                            Button("\(d.name)\(d.address.map { " (\($0))" } ?? "")") {
                                model.deviceAddress = d.address ?? "\(d.name).local"
                            }
                        }
                        Spacer()
                        Button("Erneut suchen") { bonjour.start() }.buttonStyle(.borderless)
                    }
                    .font(.callout)
                    if let last = model.history.lastFetch {
                        Text("Zuletzt abgerufen: \(TimeFmt.dateTime(last))").font(.caption).foregroundStyle(.secondary)
                    }
                }

                if !model.deviceStatus.isEmpty {
                    Card(title: "Gerätestatus") {
                        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 4) {
                            ForEach(Array(model.deviceStatus.enumerated()), id: \.offset) { _, kv in
                                GridRow { Text(kv.key).foregroundStyle(.secondary); Text(kv.value).textSelection(.enabled) }
                            }
                        }
                    }
                }

                Card(title: "NodeMCU programmieren",
                     subtitle: "Firmware per USB-Kabel oder per WLAN (OTA) auf den ESP8266 aufspielen") {
                    Button {
                        showFlasher = true
                    } label: {
                        Label("NodeMCU programmieren …", systemImage: "cpu")
                    }
                    .buttonStyle(.borderedProminent)
                }

                Card(title: "Lokale Historie", subtitle: model.storeURL.path) {
                    Text("\(model.history.records.count) Messungen, \(model.allTrips.count) Fahrten, \(model.history.events.count) Geräte-Ereignisse")
                    HStack {
                        Button("Logdatei importieren …") { ImportPanel.run(model: model) }
                        Button("Im Finder zeigen") { NSWorkspace.shared.activateFileViewerSelecting([model.storeURL]) }
                        Spacer()
                        Button("Log auf dem Gerät löschen …", role: .destructive) { confirmClear = true }
                        Button("Lokale Historie löschen …", role: .destructive) { confirmDelete = true }
                    }
                }

                if !model.history.events.isEmpty {
                    Card(title: "Geräte-Ereignisse", subtitle: "Neustarts, Fehler usw. (neueste zuerst)") {
                        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 3) {
                            ForEach(Array(model.history.events.reversed().prefix(100))) { e in
                                GridRow {
                                    Text(TimeFmt.dateTime(e.ts)).monospacedDigit()
                                    Text(e.ev).bold().foregroundStyle(e.ev == "err" ? .red : .primary)
                                    Text(e.msg ?? "")
                                }
                            }
                        }
                        .font(.callout)
                    }
                }
            }
            .padding(20)
        }
        .onAppear { bonjour.start() }
        .onDisappear { bonjour.stop() }
        .sheet(isPresented: $showFlasher) { FlasherView().environmentObject(model) }
        .confirmationDialog("Log auf dem NodeMCU löschen?", isPresented: $confirmClear) {
            Button("Abrufen und dann löschen", role: .destructive) { Task { await model.clearDevice() } }
        } message: {
            Text("Vorher werden alle Daten abgerufen und lokal gesichert.")
        }
        .confirmationDialog("Lokale Historie löschen?", isPresented: $confirmDelete) {
            Button("Löschen", role: .destructive) { model.deleteHistory() }
        } message: {
            Text("Alle in der App gespeicherten Messungen werden entfernt. Das kann nicht rückgängig gemacht werden.")
        }
    }
}
