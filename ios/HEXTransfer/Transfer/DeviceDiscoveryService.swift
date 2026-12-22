import Foundation
import Combine
import Network

@MainActor
public final class DeviceDiscoveryService: ObservableObject {
    @Published public private(set) var deviceNames: [String] = []
    private var browser: NWBrowser?

    public func start() {
        stop()
        let browser = NWBrowser(for: .bonjour(type: "_hextransfer._tcp", domain: nil), using: .tcp)
        browser.stateUpdateHandler = { [weak self] state in
            guard case .failed = state else { return }
            Task { @MainActor in self?.deviceNames = [] }
        }
        browser.browseResultsChangedHandler = { [weak self] results, _ in
            let names = results.compactMap { result -> String? in
                if case let .service(name, _, _, _) = result.endpoint { return name }
                return nil
            }
            Task { @MainActor in self?.deviceNames = names }
        }
        self.browser = browser
        browser.start(queue: .main)
    }

    public func stop() {
        browser?.cancel()
        browser = nil
        deviceNames = []
    }
}
