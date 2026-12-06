import Foundation
import Network

/// Sucht NodeMCU-Logger im lokalen Netz (Bonjour-Service _schulweg._tcp).
@MainActor
final class BonjourBrowser: ObservableObject {
    struct Device: Identifiable, Hashable {
        let name: String
        var address: String?
        var id: String { name }
    }

    @Published private(set) var devices: [Device] = []
    @Published private(set) var isSearching = false

    private var browser: NWBrowser?
    private var resolvers: [String: NWConnection] = [:]

    func start() {
        stop()
        let params = NWParameters()
        params.includePeerToPeer = false
        let b = NWBrowser(for: .bonjour(type: "_schulweg._tcp", domain: nil), using: params)
        b.browseResultsChangedHandler = { [weak self] results, _ in
            Task { @MainActor in self?.update(results) }
        }
        b.stateUpdateHandler = { [weak self] state in
            Task { @MainActor in
                switch state {
                case .failed, .cancelled: self?.isSearching = false
                default: break
                }
            }
        }
        browser = b
        isSearching = true
        b.start(queue: .main)
    }

    func stop() {
        browser?.cancel()
        browser = nil
        resolvers.values.forEach { $0.cancel() }
        resolvers.removeAll()
        isSearching = false
    }

    private func update(_ results: Set<NWBrowser.Result>) {
        var next: [Device] = []
        for r in results {
            guard case let .service(name, _, _, _) = r.endpoint else { continue }
            let known = devices.first { $0.name == name }
            next.append(Device(name: name, address: known?.address))
            if known?.address == nil { resolve(r.endpoint, name: name) }
        }
        devices = next.sorted { $0.name < $1.name }
    }

    /// Löst den Dienst über eine kurze TCP-Verbindung zur IP-Adresse auf.
    private func resolve(_ endpoint: NWEndpoint, name: String) {
        guard resolvers[name] == nil else { return }
        let c = NWConnection(to: endpoint, using: .tcp)
        resolvers[name] = c
        c.stateUpdateHandler = { [weak self] state in
            Task { @MainActor in
                guard let self else { return }
                switch state {
                case .ready:
                    if case let .hostPort(host, port)? = c.currentPath?.remoteEndpoint {
                        var h = "\(host)"
                        if let i = h.firstIndex(of: "%") { h = String(h[..<i]) }   // Interface-Suffix entfernen
                        if h.contains(":") { h = "[\(h)]" }                           // IPv6
                        let addr = port == 80 ? h : "\(h):\(port)"
                        if let idx = self.devices.firstIndex(where: { $0.name == name }) {
                            self.devices[idx].address = addr
                        }
                    }
                    c.cancel()
                    self.resolvers[name] = nil
                case .failed, .cancelled:
                    self.resolvers[name] = nil
                default:
                    break
                }
            }
        }
        c.start(queue: .main)
    }
}
