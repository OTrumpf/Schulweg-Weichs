import SwiftUI
import SchulwegCore

enum AppSection: String, CaseIterable, Identifiable, Hashable {
    case overview, connections, transfers, trends, lines, cancellations, trips, device
    var id: String { rawValue }
    var title: String {
        switch self {
        case .overview: return "Übersicht"
        case .connections: return "Verbindungen"
        case .transfers: return "Umstiege"
        case .trends: return "Trends"
        case .lines: return "Linien"
        case .cancellations: return "Ausfälle"
        case .trips: return "Alle Fahrten"
        case .device: return "Gerät & Daten"
        }
    }
    var icon: String {
        switch self {
        case .overview: return "gauge.with.dots.needle.33percent"
        case .connections: return "arrow.triangle.branch"
        case .transfers: return "arrow.left.arrow.right"
        case .trends: return "chart.xyaxis.line"
        case .lines: return "tram"
        case .cancellations: return "xmark.octagon"
        case .trips: return "list.bullet.rectangle"
        case .device: return "antenna.radiowaves.left.and.right"
        }
    }
}

struct ContentView: View {
    @EnvironmentObject var model: AppModel
    @State private var section: AppSection? = .overview
    @State private var showFlasher = false

    var body: some View {
        NavigationSplitView {
            List(selection: $section) {
                ForEach(AppSection.allCases) { s in
                    Label(s.title, systemImage: s.icon).tag(s)
                }
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200)
        } detail: {
            VStack(spacing: 0) {
                if let msg = model.errorMessage {
                    Banner(text: msg, color: .red) { model.errorMessage = nil }
                } else if let msg = model.message {
                    Banner(text: msg, color: .accentColor) { model.message = nil }
                }
                detail
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .navigationTitle(section?.title ?? "")
            .toolbar { toolbar }
            .sheet(isPresented: $showFlasher) { FlasherView().environmentObject(model) }
        }
    }

    @ViewBuilder private var detail: some View {
        if model.history.records.isEmpty && section != .device {
            EmptyStateView()
        } else {
            switch section ?? .overview {
            case .overview: OverviewView()
            case .connections: ConnectionsView()
            case .transfers: TransfersView()
            case .trends: TrendsView()
            case .lines: LinesView()
            case .cancellations: CancellationsView()
            case .trips: TripsView()
            case .device: DeviceView()
            }
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .automatic) {
            Picker("Richtung", selection: $model.directionFilter) {
                ForEach(DirectionFilter.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            .frame(width: 300)
            Picker("Zeitraum", selection: $model.range) {
                ForEach(DateRange.allCases) { Text($0.label).tag($0) }
            }
            .frame(width: 190)
            Button {
                Task { await model.fetchFromDevice() }
            } label: {
                if model.isBusy { ProgressView().controlSize(.small) } else { Label("Abrufen", systemImage: "arrow.down.circle") }
            }
            .help("Neue Messungen vom NodeMCU abrufen (⌘R)")
            .disabled(model.isBusy)
            Button { ImportPanel.run(model: model) } label: { Label("Importieren", systemImage: "square.and.arrow.down") }
                .help("Logdatei importieren (⌘O)")
            Button { showFlasher = true } label: { Label("NodeMCU programmieren", systemImage: "cpu") }
                .help("Firmware per USB oder WLAN auf den NodeMCU aufspielen")
            Menu {
                ForEach(ExportKind.allCases) { k in Button(k.label) { model.exportCSV(k) } }
                Divider()
                Button("Rohdaten (JSON Lines) …") { model.exportRawLog() }
            } label: { Label("Export", systemImage: "square.and.arrow.up") }
        }
    }
}

struct Banner: View {
    let text: String
    let color: Color
    let close: () -> Void
    var body: some View {
        HStack {
            Text(text).font(.callout).textSelection(.enabled)
            Spacer()
            Button(action: close) { Image(systemName: "xmark") }.buttonStyle(.borderless)
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(color.opacity(0.15))
    }
}

struct EmptyStateView: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "tram.fill").font(.system(size: 48)).foregroundStyle(.secondary)
            Text("Noch keine Messdaten").font(.title2.bold())
            Text("Rufe das Log vom NodeMCU ab (Adresse unter „Gerät & Daten“) oder importiere eine Logdatei.\nIm Ordner Beispieldaten liegt eine Datei zum Ausprobieren.")
                .multilineTextAlignment(.center).foregroundStyle(.secondary)
            HStack {
                Button("Vom Gerät abrufen") { Task { await model.fetchFromDevice() } }
                    .buttonStyle(.borderedProminent)
                Button("Logdatei importieren …") { ImportPanel.run(model: model) }
            }
        }
        .padding(40)
    }
}
